extends RigidBody3D

const KMH_PER_MS: float = 3.6
## Air density at sea level, in kg/m³.
const AIR_DENSITY: float = 1.225
## Matches Godot's default 3D gravity, which the project does not override.
const GRAVITY: float = 9.8

@export_group("Configuration")
## Chassis configuration for this vehicle. Contact settings are read each
## physics step, while mass and center of gravity are applied on scene load.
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
const FRONT_DRIVE_SHARE: float = 0.22
const HANDBRAKE_SLIP_RATE: float = 18.0
const PEAK_SLIP: float = 0.18
const SLIDING_SLIP: float = 1.25
const SLIP_SPEED_FLOOR: float = 3.0
const SUSPENSION_LOAD_LIMIT: float = 3.5

class WheelContact:
	var offset: Vector3
	var normal: Vector3
	var velocity: Vector3
	var compression: float
	var load_n: float


class WheelVisual:
	var node: Node3D
	var rest_pose: Transform3D
	var pivot: Vector3
	var roll_axis: Vector3
	var steering_axis: Vector3
	var radius: float
	var is_front: bool
	var spin: float = 0.0


var _handling: VehicleStats
var _steering_angle: float = 0.0
var _rear_slip: float = 0.0
var _contact_ray: PhysicsRayQueryParameters3D
var _spawn_transform: Transform3D
var _reset_requested: bool = false
var _wheel_visuals: Array[WheelVisual] = []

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

	# The island places the car from its own _ready(), after this car is ready.
	_capture_spawn.call_deferred()
	_prepare_wheel_visuals()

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
	center_of_mass = rear_axle.lerp(front_axle, _handling.front_weight_distribution)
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


func _capture_spawn() -> void:
	_spawn_transform = global_transform


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _reset_requested:
		return

	state.transform = _spawn_transform
	state.linear_velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO
	_reset_requested = false
	reset_physics_interpolation()

	var seat := get_node_or_null(^"DriverSeat") as DriverSeat
	if seat != null and seat.get_driving_camera() != null:
		seat.get_driving_camera().set_active(true)


func _physics_process(delta: float) -> void:
	if controls_enabled and Input.is_action_just_pressed("reset_vehicle"):
		_reset_requested = true
		sleeping = false
		_steering_angle = 0.0
		_rear_slip = 0.0
		drivetrain.reset_motion()
		return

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


## Use mesh centers as pivots because the imported wheel origins are offset.
func _prepare_wheel_visuals() -> void:
	var axle_midpoint: float = (front_axle.z + rear_axle.z) * 0.5
	for wheel: Node3D in wheels:
		if wheel == null:
			continue

		var visual := WheelVisual.new()
		visual.node = wheel
		visual.rest_pose = wheel.transform
		visual.pivot = _wheel_centre(wheel)
		visual.radius = maxf(_wheel_radius(wheel), 0.01)
		visual.is_front = to_local(wheel.to_global(visual.pivot)).z < axle_midpoint
		visual.roll_axis = (wheel.global_basis.inverse() * global_basis.x).normalized()
		var parent_node: Node3D = wheel.get_parent_node_3d()
		visual.steering_axis = (parent_node.global_basis.inverse() * global_basis.y).normalized()
		_wheel_visuals.append(visual)


func _roll_wheels(speed: float, delta: float) -> void:
	for visual: WheelVisual in _wheel_visuals:
		if not is_instance_valid(visual.node):
			continue

		visual.spin = wrapf(visual.spin - speed * delta / visual.radius, -PI, PI)
		var steer: float = _steering_angle if visual.is_front else 0.0
		var basis: Basis = Basis(visual.steering_axis, steer) * visual.rest_pose.basis \
			* Basis(visual.roll_axis, visual.spin)
		var pivot_in_parent: Vector3 = visual.rest_pose * visual.pivot
		visual.node.transform = Transform3D(basis, pivot_in_parent - basis * visual.pivot)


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
	var planar_velocity: Vector3 = linear_velocity.slide(basis.y)
	var road_speed: float = planar_velocity.length()
	var target_angle: float = -steer_input * deg_to_rad(_handling.maximum_steering_angle)
	var steering_rate: float = _handling.steering_input_speed
	if is_zero_approx(steer_input):
		steering_rate = _handling.steering_centering_speed
	_steering_angle = move_toward(_steering_angle, target_angle, deg_to_rad(steering_rate) * delta)

	# Handbrake slip builds quickly. The tires recover more slowly when they're
	# still sliding sideways at speed. Assistance only affects that recovery.
	var sideslip: float = atan2(absf(planar_velocity.dot(basis.x)), absf(speed))
	var speed_factor: float = smoothstep(3.0, 22.0, road_speed)
	var sliding: float = speed_factor * smoothstep(0.12, 1.35, sideslip)
	var recovery: float = _handling.grip_recovery_speed * lerpf(1.0, 0.22, sliding)
	var countersteering: bool = _steering_angle * planar_velocity.dot(basis.x) < 0.0
	if countersteering:
		recovery += _handling.grip_recovery_speed * _handling.drift_assist_strength * sliding

	var slip_target: float = handbrake * smoothstep(0.8, 4.0, road_speed)
	var slip_rate: float = HANDBRAKE_SLIP_RATE if slip_target > _rear_slip else recovery
	_rear_slip = lerpf(_rear_slip, slip_target, 1.0 - exp(-slip_rate * delta))
	var rear_grip_scale: float = 1.0 - _handling.handbrake_grip_reduction * _rear_slip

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
		1.0, 0.15, smoothstep(2.0, 9.0, road_speed)
	)
	var service_brake: float = brake_input * _handling.brake_force
	var rolling_force: float = mass * GRAVITY * _handling.rolling_resistance_coefficient
	var drag: float = 0.5 * AIR_DENSITY * _handling.drag_coefficient * _handling.frontal_area
	apply_central_force(-linear_velocity * linear_velocity.length() * drag)

	_apply_axle(
		basis, front_axle, _steering_angle, _handling.front_tire_grip,
		drive * FRONT_DRIVE_SHARE, service_brake * FRONT_BRAKE_SHARE, rolling_force,
		_handling.front_weight_distribution, delta
	)
	_apply_axle(
		basis, rear_axle, 0.0, _handling.rear_tire_grip * rear_grip_scale,
		drive * (1.0 - FRONT_DRIVE_SHARE),
		service_brake * (1.0 - FRONT_BRAKE_SHARE) + handbrake_force, rolling_force,
		1.0 - _handling.front_weight_distribution, delta
	)


func _apply_axle(
	basis: Basis, axle: Vector3, steer_angle: float, grip: float,
	drive: float, brake: float, rolling_force: float, weight_share: float, delta: float
) -> void:
	var corner_weight: float = mass * GRAVITY * weight_share * 0.5
	var left: WheelContact = _sample_wheel(basis, axle, -1.0, corner_weight)
	var right: WheelContact = _sample_wheel(basis, axle, 1.0, corner_weight)

	# The bar transfers load across the axle. Clamp the transfer to the load
	# available at the inside wheel so it cannot pull the car toward the road.
	if left != null and right != null:
		var transfer: float = (left.compression - right.compression) * _handling.anti_roll_stiffness
		transfer = clampf(transfer, -left.load_n, right.load_n)
		left.load_n += transfer
		right.load_n -= transfer

	var heading: Vector3 = -basis.z.rotated(basis.y, steer_angle)
	for contact: WheelContact in [left, right]:
		if contact != null and contact.load_n > 0.0:
			_apply_wheel(contact, heading, grip, drive, brake, rolling_force, weight_share, delta)


func _sample_wheel(
	basis: Basis, axle: Vector3, side: float, corner_weight: float
) -> WheelContact:
	var stiffness: float = maxf(_handling.suspension_spring_stiffness, 1.0)
	var rest_length: float = _handling.suspension_rest_length
	var travel: float = _handling.suspension_max_travel
	var sag: float = minf(corner_weight / stiffness, travel)
	var mount: Vector3 = Vector3(axle.x * side, axle.y + rest_length - sag, axle.z)
	var mount_world: Vector3 = to_global(mount)
	# Keep the start of the probe above the road through full bump travel so
	# heavily loaded outside tires still produce force with a bottomed spring.
	_contact_ray.from = mount_world + basis.y * travel
	_contact_ray.to = mount_world - basis.y * (rest_length + travel)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_contact_ray)
	if hit.is_empty():
		return null

	var normal: Vector3 = hit.normal
	if normal.dot(basis.y) < 0.5:
		return null

	var contact := WheelContact.new()
	var point: Vector3 = hit.position
	contact.normal = normal
	contact.offset = point - global_position
	contact.velocity = linear_velocity + angular_velocity.cross(contact.offset - basis * center_of_mass)
	contact.compression = rest_length - (mount_world - point).dot(basis.y)
	var bump_stop: float = maxf(contact.compression - travel, 0.0) * stiffness * 3.0
	contact.load_n = clampf(
		stiffness * contact.compression + bump_stop
		- contact.velocity.dot(normal) * _handling.suspension_damping,
		0.0, corner_weight * SUSPENSION_LOAD_LIMIT
	)
	return contact


func _apply_wheel(
	contact: WheelContact, heading: Vector3, grip: float, drive: float,
	brake: float, rolling_force: float, weight_share: float, delta: float
) -> void:
	var forward: Vector3 = heading.slide(contact.normal).normalized()
	var lateral: Vector3 = forward.cross(contact.normal)
	var speed: float = contact.velocity.dot(forward)
	var slip: float = atan2(contact.velocity.dot(lateral), maxf(absf(speed), SLIP_SPEED_FLOOR))
	# Sliding rubber loses cornering force beyond the peak. With increasing
	# throttle or brake, the same contact patch also has less room for cornering.
	var breakaway: float = smoothstep(PEAK_SLIP, SLIDING_SLIP, absf(slip))
	var lateral_capacity: float = maxf(
		contact.load_n * grip * (1.0 - _handling.lateral_traction_loss * breakaway), 0.01
	)
	var side_force: float = lateral_capacity * tanh(-2.0 * _handling.lateral_grip * slip)
	var rolling_fade: float = clampf(
		absf(speed) / maxf(_handling.rolling_epsilon, 0.001), 0.0, 1.0
	)
	var stopping_force: float = brake * 0.5 + rolling_force * weight_share * 0.5 * rolling_fade

	var corner_mass: float = mass * weight_share * 0.5
	var stop_limit: float = speed * corner_mass / delta
	if brake > 0.0:
		var corner_weight: float = corner_mass * GRAVITY
		stop_limit += Vector3.DOWN.dot(forward) * corner_weight
		var hold: float = 1.0 - smoothstep(0.1, 0.5, contact.velocity.length())
		side_force -= Vector3.DOWN.dot(lateral) * corner_weight * hold
	var longitudinal: float = drive * 0.5 - clampf(stop_limit, -stopping_force, stopping_force)

	var force_use: float = Vector2(
		longitudinal / contact.load_n, side_force / lateral_capacity
	).length()
	var tire_force: Vector3 = (forward * longitudinal + lateral * side_force) / maxf(force_use, 1.0)
	# Applying the forces at ground level creates pitch and roll. When an
	# inside wheel unloads, the remaining contact points carry the chassis.
	apply_force(contact.normal * contact.load_n + tire_force, contact.offset)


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
