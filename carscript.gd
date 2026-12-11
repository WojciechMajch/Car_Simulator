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

## Optional source whose axle meshes contain both sides of the car.
@export var paired_wheel_source: Node3D

@export_group("Tire Effects")
@export var tire_effect_settings: TireEffectSettings = TireEffectSettings.new()

@export_group("Occupancy")
## Set by the driver's seat. While false the car still simulates - engine, idle,
## audio and dashboard keep running - but every driving input is ignored and the
## brake is held, so a car left idling stays where it was parked.
@export var controls_enabled: bool = true

const FRONT_BRAKE_SHARE: float = 0.62
const FRONT_DRIVE_SHARE: float = 0.22
const HANDBRAKE_SLIP_RATE: float = 28.0
const SLIP_SPEED_FLOOR: float = 3.0
const SUSPENSION_LOAD_LIMIT: float = 5.2
const DROOP_TRAVEL_SHARE: float = 0.36
const LONGITUDINAL_STIFFNESS: float = 14.0

class WheelContact:
	var offset: Vector3
	var normal: Vector3
	var velocity: Vector3
	var compression: float
	var load_n: float
	var collider: CollisionObject3D


class WheelVisual:
	var node: Node3D
	var rest_pose: Transform3D
	var pivot: Vector3
	var roll_axis: Vector3
	var steering_axis: Vector3
	var suspension_axis: Vector3
	var index: int


var _handling: VehicleStats
var _steering_rack := SteeringRack.new()
var _steering_angle: float:
	get:
		return _steering_rack.angle
var _front_steering_angles := Vector2.ZERO
var _rear_slip: float = 0.0
var _rolling_wheels: Array[RollingWheel] = [
	RollingWheel.new(), RollingWheel.new(), RollingWheel.new(), RollingWheel.new()
]
var _tire_effects: TireEffects
var _contact_dust: VehicleContactDust
var _contact_ray: PhysicsRayQueryParameters3D
var _surface_ray: PhysicsRayQueryParameters3D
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
		Vector3.ZERO, Vector3.ZERO, collision_mask & ~TireSurface.QUERY_LAYER, [get_rid()]
	)

	_surface_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, TireSurface.QUERY_LAYER)
	_surface_ray.hit_back_faces = true

	# The island places the car from its own _ready(), after this car is ready.
	_capture_spawn.call_deferred()
	_prepare_wheel_visuals()
	_tire_effects = TireEffects.new()
	_tire_effects.settings = tire_effect_settings if tire_effect_settings != null else TireEffectSettings.new()
	add_child(_tire_effects)
	if _tire_effects.settings.particles_enabled and _tire_effects.settings.impact_dust_enabled:
		_contact_dust = VehicleContactDust.new()
		_contact_dust.effects = _tire_effects
		max_contacts_reported = 8
		contact_monitor = true

	# A parked car writes the labels once, so the panel reads 0 / N / 0 instead of
	# being blank while the player is on foot. Both cars write the same values at
	# rest, so the order they load in does not matter.
	update_dashboard()


## Uses the assigned handling resource directly so Inspector changes to tire,
## steering and brake settings take effect during a running session.
func apply_stats() -> void:
	_handling = stats if stats != null else VehicleStats.new()
	mass = _handling.mass
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = _handling.chassis_angular_damping
	if drivetrain != null:
		drivetrain.wheel_radius = _handling.wheel_radius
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
		if _contact_dust != null:
			_contact_dust.record_chassis(state, mass)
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
		_steering_rack.angle = 0.0
		_front_steering_angles = Vector2.ZERO
		_rear_slip = 0.0
		for wheel: RollingWheel in _rolling_wheels:
			wheel.angular_speed = 0.0
			wheel.sliding = 0.0
			wheel.handbrake_slide = 0.0
			wheel.slip_angle = 0.0
			wheel.slip_ratio = 0.0
			wheel.compression = 0.0
			wheel.spin = 0.0
		_tire_effects.break_trails()
		if _contact_dust != null:
			_contact_dust.reset()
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
	# a lower RPM limit instead of running to the redline, and the audio lane that
	# answers W changes with it.
	if controls_enabled and Input.is_action_just_pressed("toggle_acceleration_mode"):
		drivetrain.toggle_acceleration_mode()

	if controls_enabled and Input.is_action_just_pressed("shift_up"):
		drivetrain.request_shift(1)

	if controls_enabled and Input.is_action_just_pressed("shift_down"):
		drivetrain.request_shift(-1)

	var brake_input: float = 1.0 if not controls_enabled else 0.0
	# At walking speed, holding throttle against the service brake lets the
	# front brakes hold the chassis while the driveline turns the rear axle.
	var burnout: bool = (
		accelerate_input > 0.8 and reverse_input > 0.8 and handbrake_input < 0.1
		and linear_velocity.length_squared() < 2.25 and drivetrain.is_forward_selected()
	)
	var front_spin: float = _axle_angular_speed(0)
	var rear_spin: float = _axle_angular_speed(2)
	# Applying the handbrake disengages rear drive while the front axle remains
	# coupled. With the brake released, both driven axles feed back wheel speed.
	var driven_spin: float = lerpf(
		front_spin, rear_spin, (1.0 - FRONT_DRIVE_SHARE) * (1.0 - handbrake_input)
	)
	if burnout:
		driven_spin = rear_spin
	drivetrain.update(delta, accelerate_input, reverse_input, clutch_input, speed, driven_spin, burnout)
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

	if _contact_dust != null:
		_contact_dust.begin_wheels()
	_apply_contact_forces(delta, speed, steer_input, brake_input, handbrake_input, burnout)
	if _contact_dust != null:
		_contact_dust.flush(delta)

	# Wheel rotation, where the model has wheels to turn.
	_roll_wheels(delta)

	# Dashboard. Every vehicle in the level shares the same labels, so only the
	# car the player is sitting in writes them; a parked car would otherwise
	# overwrite the readout of the one being driven.
	if controls_enabled:
		update_dashboard()


func _axle_angular_speed(first: int) -> float:
	return (absf(_rolling_wheels[first].angular_speed) + absf(_rolling_wheels[first + 1].angular_speed)) * 0.5


## Use mesh centers as pivots because the imported wheel origins are offset.
func _prepare_wheel_visuals() -> void:
	var model_wheels: Array[Node3D] = wheels
	if paired_wheel_source != null:
		var pivots: Array[Vector3] = []
		for axle: Vector3 in [front_axle, rear_axle]:
			for side: float in [-1.0, 1.0]:
				pivots.append(Vector3(axle.x * side, axle.y + _handling.wheel_radius, axle.z))
		model_wheels = PairedWheelMeshes.build(self, paired_wheel_source, pivots)

	var axle_midpoint: float = (front_axle.z + rear_axle.z) * 0.5
	for wheel: Node3D in model_wheels:
		if wheel == null:
			continue

		var visual := WheelVisual.new()
		visual.node = wheel
		visual.rest_pose = wheel.transform
		visual.pivot = _wheel_centre(wheel)
		var center: Vector3 = to_local(wheel.to_global(visual.pivot))
		visual.index = 0 if center.z < axle_midpoint else 2
		if center.x > 0.0:
			visual.index += 1
		visual.roll_axis = (wheel.global_basis.inverse() * global_basis.x).normalized()
		var parent_node: Node3D = wheel.get_parent_node_3d()
		visual.suspension_axis = parent_node.global_basis.inverse() * global_basis.y
		visual.steering_axis = visual.suspension_axis.normalized()
		_wheel_visuals.append(visual)


func _roll_wheels(delta: float) -> void:
	for wheel: RollingWheel in _rolling_wheels:
		wheel.advance_visual(delta)

	for visual: WheelVisual in _wheel_visuals:
		if not is_instance_valid(visual.node):
			continue

		var wheel: RollingWheel = _rolling_wheels[visual.index]
		var axle_share: float = _handling.front_weight_distribution if visual.index < 2 else (
			1.0 - _handling.front_weight_distribution
		)
		var sag: float = _static_sag(mass * GRAVITY * axle_share * 0.5)
		var steer: float = _front_steering_angles[visual.index] if visual.index < 2 else 0.0
		var basis: Basis = Basis(visual.steering_axis, steer) * visual.rest_pose.basis \
			* Basis(visual.roll_axis, wheel.spin)
		var pivot_in_parent: Vector3 = visual.rest_pose * visual.pivot
		pivot_in_parent += visual.suspension_axis * (wheel.compression - sag)
		visual.node.transform = Transform3D(basis, pivot_in_parent - basis * visual.pivot)


## The middle of a wheel's mesh, in the wheel node's own space. That is the point
## the wheel spins around; the node's origin is not on the axle in these models.
func _wheel_centre(wheel: Node3D) -> Vector3:
	var mesh_instance: MeshInstance3D = wheel as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh == null:
		return Vector3.ZERO

	return mesh_instance.mesh.get_aabb().get_center()


func _apply_contact_forces(
	delta: float, speed: float, steer_input: float, brake_input: float,
	handbrake: float, burnout: bool = false
) -> void:
	var basis: Basis = global_basis.orthonormalized()
	var planar_velocity: Vector3 = linear_velocity.slide(basis.y)
	var road_speed: float = planar_velocity.length()
	var lateral_speed: float = planar_velocity.dot(basis.x)
	var sideslip: float = atan2(lateral_speed, maxf(speed, SLIP_SPEED_FLOOR))
	var countersteering: bool = steer_input * lateral_speed > 0.0 and speed > 0.0
	_update_steering(delta, steer_input, road_speed, handbrake, sideslip, countersteering)

	var drive: float = drivetrain.get_wheel_force()
	var engine_drag: float = 0.0
	if drivetrain.is_propelling():
		if not burnout:
			drive *= 1.0 - brake_input
		if drive * speed > 0.0:
			drive *= 1.0 - smoothstep(
				drivetrain.max_speed * 0.94 / KMH_PER_MS,
				drivetrain.max_speed / KMH_PER_MS,
				road_speed
			)
	else:
		# Engine drag opposes the wheels' rotation, including in the air.
		engine_drag = absf(drive) * _handling.wheel_radius
		drive = 0.0

	var rear_handbrake: float = handbrake * _handling.handbrake_torque
	var service_brake: float = brake_input * _handling.brake_torque
	var front_drive_share: float = 0.0 if burnout else FRONT_DRIVE_SHARE
	var front_brake_share: float = 1.0 if burnout else FRONT_BRAKE_SHARE
	var front_brake: float = service_brake * front_brake_share + engine_drag * front_drive_share
	var rear_brake: float = service_brake * (1.0 - front_brake_share) + rear_handbrake
	rear_brake += engine_drag * (1.0 - front_drive_share) * (1.0 - handbrake)
	var rolling_force: float = mass * GRAVITY * _handling.rolling_resistance_coefficient
	var drag: float = 0.5 * AIR_DENSITY * _handling.drag_coefficient * _handling.frontal_area
	apply_central_force(-linear_velocity * linear_velocity.length() * drag)

	_apply_axle(
		0, basis, front_axle, _handling.front_tire_grip, drive * front_drive_share,
		front_brake, 0.0, rolling_force, _handling.front_weight_distribution, delta
	)
	_apply_axle(
		2, basis, rear_axle, _handling.rear_tire_grip, drive * (1.0 - front_drive_share) * (1.0 - handbrake),
		rear_brake, handbrake, rolling_force, 1.0 - _handling.front_weight_distribution, delta
	)


func _update_steering(
	delta: float, input: float, speed: float, handbrake: float, sideslip: float, countersteering: bool
) -> void:
	var normal_lock: float = deg_to_rad(_handling.maximum_steering_angle)
	var extra: float = handbrake * _handling.handbrake_steering_extra * (1.0 - smoothstep(3.0, 9.0, speed))
	var correction: float = 0.0
	if countersteering:
		correction = (
			smoothstep(0.10, 0.46, absf(sideslip)) * smoothstep(3.0, 8.0, speed)
		)
		extra += _handling.drift_steering_angle * correction * smoothstep(0.22, 0.85, absf(sideslip))
	var lock: float = minf(normal_lock + deg_to_rad(extra), deg_to_rad(85.0))
	# Keep already-applied extra lock with the key held. Changes in slip alone
	# never pull the rack back through the driver's hand.
	if -input * _steering_angle > 0.0:
		lock = maxf(lock, absf(_steering_angle))
	var command: float = -input
	if countersteering:
		var tangent: float = clampf(-sideslip / lock, -1.0, 1.0)
		if absf(tangent) > absf(command):
			command = lerpf(command, tangent, _handling.drift_assist_strength * correction)

	var rate: float = deg_to_rad(_handling.countersteering_speed) * correction
	rate = maxf(rate, normal_lock / _handling.steering_lock_time * 2.8 * handbrake)
	_steering_rack.advance(
		delta, command, lock, _handling.steering_lock_time,
		deg_to_rad(_handling.steering_centering_speed),
		deg_to_rad(_handling.steering_reversal_speed), rate
	)

	_front_steering_angles = Vector2(_steering_angle, _steering_angle)
	if is_zero_approx(_steering_angle):
		return

	# Both wheels share a geometric turning center. Blend toward parallel only
	# near the extra drift lock, where that geometry would bind the inner tire.
	var wheelbase: float = maxf(absf(rear_axle.z - front_axle.z), 0.1)
	var angle: float = absf(_steering_angle)
	var radius: float = wheelbase / tan(angle)
	var ackermann: float = _handling.ackermann_strength * (1.0 - smoothstep(
		deg_to_rad(68.0), deg_to_rad(85.0), angle
	))
	for side in 2:
		var lateral: float = (float(side) * 2.0 - 1.0) * front_axle.x
		var wheel_radius: float = maxf(radius + signf(_steering_angle) * lateral, wheelbase * 0.09)
		var wheel_angle: float = signf(_steering_angle) * atan2(wheelbase, wheel_radius)
		_front_steering_angles[side] = lerpf(_steering_angle, wheel_angle, ackermann)


func _apply_axle(
	first_wheel: int, basis: Basis, axle: Vector3, grip: float,
	drive: float, brake: float, handbrake: float, rolling_force: float, weight_share: float, delta: float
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

	var rear: bool = first_wheel == 2
	var contacts: Array[WheelContact] = [left, right]
	var slide_sum: float = 0.0
	var load_sum: float = 0.0
	for side in contacts.size():
		var index: int = first_wheel + side
		var wheel: RollingWheel = _rolling_wheels[index]
		var contact: WheelContact = contacts[side]
		var travel: float = _handling.suspension_max_travel
		var droop: float = -travel * DROOP_TRAVEL_SHARE
		var compression: float = droop
		if contact != null:
			compression = clampf(contact.compression, droop, travel)
		# A short unsprung extension response keeps wheels from popping down
		# at a crest. Grounded compression follows the sampled road directly.
		if compression >= wheel.compression:
			wheel.compression = compression
		else:
			wheel.compression = move_toward(wheel.compression, compression, 5.0 * delta)
		if contact == null or contact.load_n <= 0.0:
			wheel.step_air(delta, _handling.wheel_radius, _handling.wheel_inertia, drive * 0.5, brake * 0.5)
			var grip_decay: float = exp(-_handling.grip_recovery_speed * delta)
			wheel.sliding *= grip_decay
			wheel.handbrake_slide *= grip_decay
			_tire_effects.leave_ground(index)
			continue

		if _contact_dust != null:
			_contact_dust.record_wheel(
				index, global_position + contact.offset, contact.normal, contact.collider,
				contact.velocity, contact.load_n / corner_weight
			)
		var steer: float = 0.0 if rear else _front_steering_angles[side]
		var heading: Vector3 = -basis.z.rotated(basis.y, steer)
		_apply_wheel(index, contact, heading, grip, drive, brake, handbrake, rolling_force, weight_share, delta)
		slide_sum += maxf(wheel.sliding, wheel.handbrake_slide) * contact.load_n
		load_sum += contact.load_n
	if rear:
		_rear_slip = slide_sum / maxf(load_sum, 1.0)


func _static_sag(corner_weight: float) -> float:
	return minf(
		corner_weight / maxf(_handling.suspension_spring_stiffness, 1.0),
		_handling.suspension_max_travel
	)


func _sample_wheel(
	basis: Basis, axle: Vector3, side: float, corner_weight: float
) -> WheelContact:
	var stiffness: float = maxf(_handling.suspension_spring_stiffness, 1.0)
	var rest_length: float = _handling.suspension_rest_length
	var travel: float = _handling.suspension_max_travel
	var sag: float = _static_sag(corner_weight)
	var mount: Vector3 = Vector3(axle.x * side, axle.y + rest_length - sag, axle.z)
	var mount_world: Vector3 = to_global(mount)
	# Keep the start of the probe above the road through full bump travel so
	# heavily loaded outside tires still produce force with a bottomed spring.
	_contact_ray.from = mount_world + basis.y * travel
	_contact_ray.to = mount_world - basis.y * (rest_length + travel * DROOP_TRAVEL_SHARE)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_contact_ray)
	if hit.is_empty():
		return null

	var normal: Vector3 = hit.normal
	if normal.dot(basis.y) < 0.5:
		return null

	var contact := WheelContact.new()
	var point: Vector3 = hit.position
	contact.collider = hit.collider as CollisionObject3D
	contact.normal = normal
	contact.offset = point - global_position
	contact.velocity = linear_velocity + angular_velocity.cross(contact.offset - basis * center_of_mass)
	contact.compression = rest_length - (mount_world - point).dot(basis.y)
	var bump: float = maxf(contact.compression - 0.72 * travel, 0.0)
	var bump_stop: float = stiffness * bump * (2.0 + 5.0 * bump / maxf(travel, 0.01))
	var suspension_speed: float = contact.velocity.dot(normal)
	# Compression is measured along the ray. Its rate changes by the plane
	# projection on a bank or a slope relative to the contact normal.
	suspension_speed /= normal.dot(basis.y)
	var damping: float = _handling.suspension_rebound if suspension_speed > 0.0 else (
		_handling.suspension_damping
	)
	contact.load_n = clampf(
		stiffness * contact.compression + bump_stop - suspension_speed * damping,
		0.0, corner_weight * SUSPENSION_LOAD_LIMIT
	)
	return contact


func _apply_wheel(
	wheel_index: int, contact: WheelContact, heading: Vector3, grip: float,
	drive: float, brake: float, handbrake: float, rolling_force: float, weight_share: float, delta: float
) -> void:
	var forward: Vector3 = heading.slide(contact.normal).normalized()
	var lateral: Vector3 = forward.cross(contact.normal)
	var speed: float = contact.velocity.dot(forward)
	var lateral_speed: float = contact.velocity.dot(lateral)
	var local_speed: float = contact.velocity.slide(contact.normal).length()
	var angle_floor: float = lerpf(1.65, SLIP_SPEED_FLOOR, smoothstep(2.0, 5.0, local_speed))
	var radius: float = _handling.wheel_radius
	var wheel: RollingWheel = _rolling_wheels[wheel_index]
	wheel.slip_angle = atan2(lateral_speed, maxf(absf(speed), angle_floor))
	var circumferential_speed: float = wheel.angular_speed * radius
	wheel.slip_ratio = _tire_slip_ratio(circumferential_speed, speed)

	var corner_mass: float = mass * weight_share * 0.5
	var corner_weight: float = corner_mass * GRAVITY
	var point: Vector3 = global_position + contact.offset
	var surface: Dictionary = TireSurface.sample(
		get_world_3d().direct_space_state, _surface_ray, point, contact.normal, contact.collider
	)
	var surface_grip: float = 1.0
	match int(surface.kind):
		TireSurface.Kind.DIRT:
			surface_grip = _handling.dirt_grip
		TireSurface.Kind.GRASS:
			surface_grip = _handling.grass_grip

	var lateral_skid: float = smoothstep(0.17, 1.10, absf(wheel.slip_angle))
	lateral_skid *= lerpf(
		smoothstep(0.65, 6.0, absf(lateral_speed)), 1.0, smoothstep(8.0, 17.0, local_speed)
	)
	var longitudinal_skid: float = smoothstep(0.10, 0.62, absf(wheel.slip_ratio))
	var wheelspin_weight: float = _handling.power_slide_strength if wheel_index >= 2 else 0.54
	var grip_loss: float = maxf(lateral_skid, longitudinal_skid * wheelspin_weight)
	var recovery: float = _handling.grip_recovery_speed * lerpf(1.30, 0.48, lateral_skid)
	var transition: float = 15.0 if grip_loss > wheel.sliding else recovery
	wheel.sliding = lerpf(wheel.sliding, grip_loss, 1.0 - exp(-transition * delta))
	var lock: float = handbrake * smoothstep(0.15, 0.70, absf(wheel.slip_ratio))
	lock *= smoothstep(0.7, 3.2, local_speed)
	var lock_rate: float = HANDBRAKE_SLIP_RATE if lock > wheel.handbrake_slide else recovery
	wheel.handbrake_slide = lerpf(wheel.handbrake_slide, lock, 1.0 - exp(-lock_rate * delta))

	# Relative load changes the coefficient, while the actual normal load still
	# sets force capacity. Unloaded tires contribute no force.
	var load_ratio: float = contact.load_n / corner_weight
	var load_factor: float = clampf(pow(maxf(load_ratio, 0.20), -_handling.tire_load_sensitivity), 0.76, 1.22)
	var traction: float = contact.load_n * load_factor * surface_grip
	var peak_side: float = traction * grip
	var long_slide: float = maxf(longitudinal_skid, wheel.sliding * (1.0 - _handling.drift_drive_grip))
	var locked_grip: float = lerpf(1.0, _handling.drifting_handbrake_drag, smoothstep(1.0, 7.0, local_speed))
	# Upon release the tire keeps some longitudinal breakaway until it spins
	# back toward road speed. Lateral recovery continues through the slide.
	var lock_drag: float = wheel.handbrake_slide * maxf(handbrake, 0.38 * longitudinal_skid)
	var limits := Vector2(
		traction * _handling.longitudinal_grip * (1.0 - _handling.longitudinal_traction_loss * long_slide)
			* lerpf(1.0, locked_grip, lock_drag),
		peak_side * (1.0 - _handling.lateral_traction_loss * wheel.sliding)
			* (1.0 - _handling.handbrake_grip_reduction * wheel.handbrake_slide)
	)
	limits = limits.max(Vector2(0.01, 0.01))

	var side_demand: float = peak_side * tanh(-2.0 * _handling.lateral_grip * wheel.slip_angle)
	# Resolve tiny parking slips without making the body cross zero lateral
	# speed in a single step. Normal cornering still uses the tire curve.
	var low_speed_blend: float = 1.0 - smoothstep(0.6, 2.8, local_speed)
	var side_limit: float = corner_mass * absf(lateral_speed) / delta
	side_demand = lerpf(side_demand, clampf(side_demand, -side_limit, side_limit), low_speed_blend)
	var hold: float = 1.0 - smoothstep(0.1, 0.6, local_speed)
	if brake > 0.0:
		side_demand -= Vector3.DOWN.dot(lateral) * corner_weight * hold

	var stiffness: float = LONGITUDINAL_STIFFNESS * traction / maxf(absf(speed), SLIP_SPEED_FLOOR)
	var rolling_fade: float = clampf(absf(speed) / maxf(_handling.rolling_epsilon, 0.001), 0.0, 1.0)
	var rolling_torque: float = rolling_force * weight_share * 0.5 * rolling_fade * radius
	var force: Vector2 = wheel.solve_patch(
		delta, radius, _handling.wheel_inertia, drive * 0.5, brake * 0.5 + rolling_torque,
		speed, stiffness, side_demand, limits
	)
	if brake > 0.0 and is_zero_approx(wheel.angular_speed):
		force.x -= Vector3.DOWN.dot(forward) * corner_weight * hold
		force /= maxf((force / limits).length(), 1.0)
	apply_force(contact.normal * contact.load_n + forward * force.x + lateral * force.y, contact.offset)

	var wheel_speed: float = wheel.angular_speed * radius
	wheel.slip_ratio = _tire_slip_ratio(wheel_speed, speed)
	_tire_effects.update_wheel(
		wheel_index, point, contact.normal, contact.velocity, wheel.slip_angle,
		lateral_speed, speed, wheel_speed, load_ratio, contact.collider, delta,
		absf(force.x) / contact.load_n, surface
	)


func _tire_slip_ratio(tread_speed: float, road_speed: float) -> float:
	return (tread_speed - road_speed) / maxf(maxf(absf(tread_speed), absf(road_speed)), SLIP_SPEED_FLOOR)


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
