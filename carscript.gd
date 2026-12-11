extends RigidBody3D

const KMH_PER_MS: float = 3.6
## Air density at sea level, in kg/m³.
const AIR_DENSITY: float = 1.225
## Matches Godot's default 3D gravity, which the project does not override.
const GRAVITY: float = 9.8

@export_group("Configuration")
## Chassis configuration for this vehicle. Mass, steering, brakes and resistance
## are copied from here when the car enters the tree, so another vehicle is
## another .tres instead of another controller. Engine and gearbox numbers stay
## on the Drivetrain's own nodes.
@export var stats: VehicleStats
## Engine and gearbox configuration for this vehicle, forwarded to `drivetrain`
## when the car enters the tree. Empty keeps whatever the Drivetrain's own nodes
## are set to, so a car without a resource still runs.
@export var engine_specs: EngineSpecs

@export var drivetrain: Drivetrain
@export var engine_audio: EngineAudio
@export var acceleration_audio: AccelerationAudio
@export var hard_acceleration_audio: AccelerationAudio

@export_group("Wheels")
## Wheel nodes that roll with road speed, one entry per wheel. A model whose
## wheels are part of the body simply leaves this empty and has none to turn.
@export var wheels: Array[Node3D] = []

## Axle positions at static ride height. X is half the track, Y is the
## road height in body space, and Z is the position along the chassis.
@export var front_axle: Vector3 = Vector3(0.86, 1.955, -1.53)
@export var rear_axle: Vector3 = Vector3(0.86, 1.955, 1.58)

@export_group("Occupancy")
## Set by the driver's seat. While false the car still simulates - engine, idle,
## audio and dashboard keep running - but every driving input is ignored and the
## brake is held, so a car left idling stays where it was parked.
@export var controls_enabled: bool = true

const FRONT_BRAKE_SHARE: float = 0.62
const FRONT_DRIVE_SHARE: float = 0.30
const MAX_STEERING_ANGLE: float = 0.48
const STEERING_RESPONSE: float = 15.0
const STEERING_LATERAL_ACCEL: float = 9.0
const SLIP_SPEED_FLOOR: float = 3.0
const SUSPENSION_LOAD_LIMIT: float = 3.5

var _handling: VehicleStats
var _steering_angle: float = 0.0
var _rear_slip: float = 0.0
var _contact_ray: PhysicsRayQueryParameters3D

## The level's dashboard, looked up softly because a vehicle scene also loads on
## its own; a car without a dashboard simply writes no readout.
@onready var rpm_label: Label = get_node_or_null(
	^"../Dashboard/panel/VBoxContainer/RPMlabel"
) as Label
@onready var gear_label: Label = get_node_or_null(
	^"../Dashboard/panel/VBoxContainer/Gearlabel"
) as Label
@onready var speed_label: Label = get_node_or_null(
	^"../Dashboard/panel/VBoxContainer/Speedlabel"
) as Label
@onready var mode_label: Label = get_node_or_null(
	^"../Dashboard/panel/VBoxContainer/Modelabel"
) as Label

## Engine state at the end of the last frame, so the shut-down sound can be
## played once per shutdown instead of every frame the engine stays off.
var _engine_was_running: bool = false


func _ready() -> void:
	apply_stats()
	apply_engine_specs()
	_contact_ray = PhysicsRayQueryParameters3D.create(
		Vector3.ZERO, Vector3.ZERO, collision_mask, [get_rid()]
	)

	# A parked car writes the labels once, so the panel reads 0 / N / 0 instead of
	# being blank while the player is on foot. Both cars write the same values at
	# rest, so the order they load in does not matter.
	update_dashboard()


## Uses the assigned handling resource directly so Inspector changes to tire,
## steering and brake settings take effect during a running session.
func apply_stats() -> void:
	_handling = stats if stats != null else VehicleStats.new()
	mass = _handling.mass
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = (front_axle + rear_axle) * 0.5
	center_of_mass.x = 0.0
	center_of_mass.y += _handling.center_of_mass_height


## Copies the engine and gearbox configuration onto the Drivetrain. The engine
## settings themselves stay owned by `CarEngine` and `Transmission`; this only
## hands them the resource the vehicle carries.
func apply_engine_specs() -> void:
	if engine_specs == null:
		return

	if drivetrain == null:
		push_warning(
			"carscript: %s has EngineSpecs but no Drivetrain to apply them to." % name
		)
		return

	drivetrain.apply_specs(engine_specs)


func _physics_process(delta: float) -> void:
	var forward := -global_transform.basis.z
	var speed := linear_velocity.dot(forward)

	# Read input once per frame; the coordinator owns what it means.
	var accelerate_input := Input.get_action_strength("accelerate")
	var reverse_input := Input.get_action_strength("reverse")
	var clutch_input := Input.get_action_strength("clutch")
	var handbrake_input := Input.get_action_strength("handbrake")
	var steer_input := Input.get_axis("steer_left", "steer_right")

	# Nobody is in the seat: the car is parked. The engine keeps its state and the
	# drivetrain keeps simulating, but no key reaches them. The clutch is held in
	# so a car left in gear cannot creep away, and the brake holds the car.
	if not controls_enabled:
		accelerate_input = 0.0
		reverse_input = 0.0
		clutch_input = 1.0
		handbrake_input = 0.0
		steer_input = 0.0

	if controls_enabled and Input.is_action_just_pressed("engine_start_stop"):
		drivetrain.toggle_engine()

		# The sounds follow the key: starting runs the crank -> ignition -> idle
		# sequence, and switching off silences whatever is playing.
		if drivetrain.is_engine_running():
			engine_audio.play_start_sequence()
		else:
			engine_audio.stop()

	# Ctrl switches the acceleration mode. Light is the default: the engine holds
	# about 3200 RPM instead of running to the redline, and the audio lane that
	# answers W changes with it.
	if controls_enabled and Input.is_action_just_pressed("toggle_acceleration_mode"):
		drivetrain.toggle_acceleration_mode()

	if controls_enabled and Input.is_action_just_pressed("shift_up"):
		drivetrain.request_shift(1)

	if controls_enabled and Input.is_action_just_pressed("shift_down"):
		drivetrain.request_shift(-1)

	var brake_input: float = 1.0 if not controls_enabled else 0.0
	drivetrain.update(delta, accelerate_input, reverse_input, clutch_input, speed)
	if controls_enabled:
		brake_input = reverse_input
		if drivetrain.is_reverse_selected():
			brake_input = accelerate_input
			if speed > Drivetrain.REVERSE_BRAKE_SPEED:
				brake_input = maxf(brake_input, reverse_input)

	var engine_running: bool = drivetrain.is_engine_running()

	# A stall stops the engine without the key, so the audio follows its state.
	if not engine_running:
		engine_audio.stop()

	# The shut-down sound is an edge, not a state: it plays on the frame the engine
	# stops, whether the key did it or a stall did, and is left to finish.
	if _engine_was_running and not engine_running:
		engine_audio.play_stop_sound()

	_engine_was_running = engine_running

	# One lane per acceleration mode, and only the selected one sounds. The lanes
	# are exclusive with the idle loop: it waits while one of them sounds and
	# comes back when its release track has finished.
	var light_acceleration: bool = drivetrain.is_light_acceleration()
	acceleration_audio.update(accelerate_input, engine_running, light_acceleration)
	hard_acceleration_audio.update(accelerate_input, engine_running, not light_acceleration)
	engine_audio.set_idle_suppressed(
		acceleration_audio.is_active() or hard_acceleration_audio.is_active()
	)

	_apply_contact_forces(delta, speed, steer_input, brake_input, handbrake_input)

	# Wheel rotation, where the model has wheels to turn.
	_roll_wheels(speed, delta)

	# Dashboard. Every vehicle in the level shares the same labels, so only the
	# car the player is sitting in writes them; a parked car would otherwise
	# overwrite the readout of the one being driven.
	if controls_enabled:
		update_dashboard()


## Rolls every wheel that `wheels` names, each about its own axle. Two things
## are worked out per wheel instead of assumed: the axle is the car's lateral
## axis mapped into the wheel's own space, so a wheel node that is mirrored or
## already rotated turns the way it points, and the turn happens around the
## middle of the wheel's mesh rather than the node's origin, which on the
## imported models sits off the axle - turning the node as it is would swing the
## wheel out of its arch instead of rolling it.
func _roll_wheels(speed: float, delta: float) -> void:
	if wheels.is_empty():
		return

	var lateral: Vector3 = global_transform.basis.x.normalized()

	for wheel: Node3D in wheels:
		if wheel == null or not wheel.is_inside_tree():
			continue

		# Forward travel turns the wheels the other way round the right-hand
		# axis, so a positive road speed is a negative roll angle.
		var angle: float = -speed * delta / _wheel_radius(wheel)
		if is_zero_approx(angle):
			continue

		var axle: Vector3 = wheel.global_transform.basis.inverse() * lateral
		var centre: Vector3 = _wheel_centre(wheel)
		wheel.transform = wheel.transform \
			* Transform3D(Basis.IDENTITY, centre) \
			* Transform3D(Basis(axle.normalized(), angle), Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -centre)


## A wheel's rolling radius, taken from its own mesh so a model with larger
## wheels does not appear to slip. A wheel that is not a mesh of its own falls
## back to the radius the drivetrain is geared for.
func _wheel_radius(wheel: Node3D) -> float:
	var mesh_instance: MeshInstance3D = wheel as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh == null:
		return drivetrain.wheel_radius

	var size: Vector3 = mesh_instance.mesh.get_aabb().size
	return maxf(maxf(size.x, size.y), size.z) * 0.5


## The middle of a wheel's mesh, in the wheel node's own space. That is the point
## the wheel spins around; the node's origin is not on the axle in these models.
func _wheel_centre(wheel: Node3D) -> Vector3:
	var mesh_instance: MeshInstance3D = wheel as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh == null:
		return Vector3.ZERO

	return mesh_instance.mesh.get_aabb().get_center()


func _apply_contact_forces(
	delta: float, speed: float, steer_input: float, brake_input: float, handbrake: float
) -> void:
	var basis: Basis = global_basis.orthonormalized()
	var road_speed: float = linear_velocity.slide(basis.y).length()
	var wheelbase: float = rear_axle.z - front_axle.z
	var steering_limit: float = atan(
		wheelbase * STEERING_LATERAL_ACCEL
		/ (road_speed * road_speed + wheelbase * STEERING_LATERAL_ACCEL / tan(MAX_STEERING_ANGLE))
	)
	var target_angle: float = -steer_input * minf(
		steering_limit * _handling.steering_sensitivity, MAX_STEERING_ANGLE
	)
	_steering_angle = lerpf(
		_steering_angle, target_angle, 1.0 - exp(-STEERING_RESPONSE * delta)
	)

	# Blend into rear slip at cornering speeds. Fade the effect when going
	# straight, crawling, or travelling at highway speed.
	var drift_speed: float = _handling.steering_full_yaw_speed
	var drift_window: float = (
		smoothstep(drift_speed * 0.45, drift_speed * 1.35, speed)
		* (1.0 - smoothstep(25.0, 40.0, road_speed))
	)
	var cornering: float = maxf(absf(steer_input), absf(_steering_angle) / MAX_STEERING_ANGLE)
	var slip_target: float = handbrake * drift_window * lerpf(0.22, 1.0, cornering)
	var slip_rate: float = 9.0 if slip_target > _rear_slip else _handling.grip_recovery_speed
	_rear_slip = lerpf(_rear_slip, slip_target, 1.0 - exp(-slip_rate * delta))
	var sideslip: float = atan2(absf(linear_velocity.dot(basis.x)), maxf(absf(speed), 1.0))
	var drift_limit: float = smoothstep(0.38, 0.72, sideslip)
	var rear_grip_scale: float = 1.0 - _handling.handbrake_grip_reduction * _rear_slip
	rear_grip_scale = lerpf(rear_grip_scale, 1.0, drift_limit * _handling.drift_assist_strength)

	var drive: float = drivetrain.get_wheel_force()
	if drivetrain.is_propelling():
		drive *= 1.0 - brake_input
		if drive * speed > 0.0:
			drive *= 1.0 - smoothstep(
				drivetrain.max_speed * 0.94 / KMH_PER_MS,
				drivetrain.max_speed / KMH_PER_MS,
				road_speed
			)
	elif drive * speed < 0.0:
		var stop_force: float = mass * absf(speed) / delta
		drive = clampf(drive, -stop_force, stop_force)

	var handbrake_force: float = handbrake * _handling.handbrake_force * lerpf(
		1.0, 0.25 + 0.45 * slip_target, smoothstep(2.0, 8.0, road_speed)
	)
	var service_brake: float = brake_input * _handling.brake_force
	var rolling_force: float = mass * GRAVITY * _handling.rolling_resistance_coefficient
	var drag: float = 0.5 * AIR_DENSITY * _handling.drag_coefficient * _handling.frontal_area
	apply_central_force(-linear_velocity * linear_velocity.length() * drag)

	var front_contacts: int = _apply_axle(
		basis, front_axle, _steering_angle, _handling.front_tire_grip,
		drive * FRONT_DRIVE_SHARE, service_brake * FRONT_BRAKE_SHARE, rolling_force, delta
	)
	var rear_contacts: int = _apply_axle(
		basis, rear_axle, 0.0, _handling.rear_tire_grip * rear_grip_scale,
		drive * (1.0 - FRONT_DRIVE_SHARE),
		service_brake * (1.0 - FRONT_BRAKE_SHARE) + handbrake_force, rolling_force, delta
	)
	if front_contacts > 0 and rear_contacts > 0:
		var yaw_rate: float = angular_velocity.dot(basis.y)
		var excess_yaw: float = maxf(absf(yaw_rate) - _handling.max_steering_yaw_rate, 0.0)
		var correction: float = signf(yaw_rate) * excess_yaw * _handling.steering_force
		apply_torque(-basis.y * correction * _handling.drift_assist_strength)


func _apply_axle(
	basis: Basis, axle: Vector3, steer_angle: float, grip: float,
	drive: float, brake: float, rolling_force: float, delta: float
) -> int:
	var contacts: int = 0
	var corner_weight: float = mass * GRAVITY * 0.25
	var stiffness: float = maxf(_handling.suspension_spring_stiffness, 1.0)
	var rest_length: float = _handling.suspension_rest_length
	var travel: float = _handling.suspension_max_travel
	var sag: float = minf(corner_weight / stiffness, travel)
	var com: Vector3 = basis * center_of_mass
	var heading: Vector3 = -basis.z.rotated(basis.y, steer_angle)

	for side: float in [-1.0, 1.0]:
		var mount: Vector3 = Vector3(axle.x * side, axle.y + rest_length - sag, axle.z)
		_contact_ray.from = to_global(mount)
		_contact_ray.to = _contact_ray.from - basis.y * (rest_length + travel)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_contact_ray)
		if hit.is_empty():
			continue

		var normal: Vector3 = hit.normal
		if normal.dot(basis.y) < 0.5:
			continue

		var point: Vector3 = hit.position
		# Contact-point forces create pitch and roll, so the resulting spring
		# loads supply the next frame's weight transfer and grip.
		var offset: Vector3 = point - global_position
		var velocity: Vector3 = linear_velocity + angular_velocity.cross(offset - com)
		var compression: float = rest_length - _contact_ray.from.distance_to(point)
		var bump_stop: float = maxf(compression - travel, 0.0) * stiffness * 3.0
		var load_n: float = clampf(
			stiffness * compression + bump_stop - velocity.dot(normal) * _handling.suspension_damping,
			0.0, corner_weight * SUSPENSION_LOAD_LIMIT
		)
		if load_n <= 0.0:
			continue

		contacts += 1
		var forward: Vector3 = heading.slide(normal).normalized()
		var lateral: Vector3 = forward.cross(normal)
		var speed: float = velocity.dot(forward)
		var slip: float = velocity.dot(lateral) / maxf(absf(speed), SLIP_SPEED_FLOOR)
		var lateral_capacity: float = maxf(load_n * grip, 0.01)
		var side_force: float = lateral_capacity * tanh(-2.0 * _handling.lateral_grip * slip)
		var rolling_fade: float = clampf(absf(speed) / maxf(_handling.rolling_epsilon, 0.001), 0.0, 1.0)
		var stopping_force: float = brake * 0.5 + rolling_force * 0.25 * rolling_fade
		var longitudinal: float = drive * 0.5

		# Cancel available momentum at walking speed, including gravity when
		# holding the service brake on a slope.
		var stop_limit: float = speed * mass * 0.25 / delta
		if brake > 0.0:
			stop_limit += Vector3.DOWN.dot(forward) * corner_weight
			var hold: float = 1.0 - smoothstep(0.1, 0.5, velocity.length())
			side_force -= Vector3.DOWN.dot(lateral) * corner_weight * hold
		longitudinal -= clampf(stop_limit, -stopping_force, stopping_force)

		# Longitudinal and lateral demands share the same contact patch.
		var force_use: float = Vector2(longitudinal / load_n, side_force / lateral_capacity).length()
		var tire_force: Vector3 = (forward * longitudinal + lateral * side_force) / maxf(force_use, 1.0)
		apply_force(normal * load_n + tire_force, offset)

	return contacts


func update_dashboard() -> void:
	# A vehicle assembled without the level's dashboard has no labels to write.
	if rpm_label == null:
		return

	var speed := linear_velocity.length() * KMH_PER_MS
	
	rpm_label.text = "RPM: %d" % int(drivetrain.get_engine_rpm())
	gear_label.text = "GEAR: " + drivetrain.get_gear_name()
	speed_label.text = "SPEED: %d km/h" % int(speed)
	mode_label.text = "MODE: " + ("LIGHT" if drivetrain.is_light_acceleration() else "HARD")


## Called by the driver's seat when the player enters or leaves. Nothing in the
## drivetrain is touched here, so the engine keeps whatever state it had: it
## idles on after the player walks away if it was running, and stays off if it
## was off. Only the keys stop reaching it.
func set_controls_enabled(value: bool) -> void:
	controls_enabled = value
