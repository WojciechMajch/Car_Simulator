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

@export_group("Damage")
@export var damage_settings: VehicleDamageSettings = VehicleDamageSettings.new()

var _damage: VehicleDamage
var _missing_wheels: Dictionary = {}

@export_group("Occupancy")
## Set by the driver's seat. While false the car still simulates - engine, idle,
## audio and dashboard keep running - but every driving input is ignored and the
## brake is held, so a car left idling stays where it was parked.
@export var controls_enabled: bool = true

const FRONT_BRAKE_SHARE: float = 0.62
const FRONT_DRIVE_SHARE: float = 0.22
const HANDBRAKE_SLIP_RATE: float = 28.0
const PEAK_SLIP: float = 0.18
const SLIDING_SLIP: float = 1.25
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
var _steering_angle: float = 0.0
var _front_steering_angles := Vector2.ZERO
var _rear_slip: float = 0.0
var _rear_slip_angle: float = 0.0
var _rolling_wheels: Array[RollingWheel] = [
	RollingWheel.new(), RollingWheel.new(), RollingWheel.new(), RollingWheel.new()
]
var _tire_effects: TireEffects
var _contact_dust: VehicleContactDust
var _contact_ray: PhysicsRayQueryParameters3D
var _spawn_transform: Transform3D
var _manual_recovery := VehicleRecovery.new()
var _reset_requested: bool = false
var _wheel_visuals: Array[WheelVisual] = []

## Engine state at the end of the last frame, so the shut-down sound can be
## played once per shutdown instead of every frame the engine stays off.
var _engine_was_running: bool = false
var _is_being_towed: bool = false


func _ready() -> void:
	add_to_group(&"towable_vehicles")
	_damage = VehicleDamage.new()
	_damage.name = "VehicleDamage"
	_damage.body = self
	_damage.settings = damage_settings if damage_settings != null else VehicleDamageSettings.new()
	add_child(_damage)
	apply_stats()
	apply_engine_specs()
	_contact_ray = PhysicsRayQueryParameters3D.create(
		Vector3.ZERO, Vector3.ZERO, collision_mask & ~TireSurface.QUERY_LAYER, [get_rid()]
	)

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



## Uses the assigned handling resource directly so Inspector changes to tire,
## steering and brake settings take effect during a running session.
func apply_stats() -> void:
	_handling = stats if stats != null else VehicleStats.new()
	mass = _handling.mass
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
		if state.get_contact_count() > 0:
			var mounts := get_node_or_null(^"Attachments")
			if mounts:
				mounts.ram_contact(state)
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


func needs_manual_recovery() -> bool:
	return _manual_recovery.active or global_basis.y.dot(Vector3.UP) < 0.50


func can_manually_recover() -> bool:
	return (
		not is_destroyed() and not controls_enabled and not _manual_recovery.active and needs_manual_recovery()
		and linear_velocity.length() <= 0.55 and angular_velocity.length() <= 0.45
	)


func begin_manual_recovery() -> bool:
	if not can_manually_recover():
		return false

	var wheel_points := PackedVector3Array([
		Vector3(-front_axle.x, front_axle.y, front_axle.z),
		front_axle,
		Vector3(-rear_axle.x, rear_axle.y, rear_axle.z),
		rear_axle,
	])
	if not _manual_recovery.begin(self, wheel_points):
		return false
	_steering_angle = 0.0
	_front_steering_angles = Vector2.ZERO
	_rear_slip = 0.0
	_rear_slip_angle = 0.0
	for wheel: RollingWheel in _rolling_wheels:
		wheel.angular_speed = 0.0
	_tire_effects.break_trails()
	if _contact_dust != null:
		_contact_dust.reset()
	drivetrain.reset_motion()
	return true


func _physics_process(delta: float) -> void:
	if _manual_recovery.active:
		_manual_recovery.advance(self, delta)
		return

	if controls_enabled and Input.is_action_just_pressed("reset_vehicle"):
		_reset_requested = true
		sleeping = false
		_steering_angle = 0.0
		_front_steering_angles = Vector2.ZERO
		_rear_slip = 0.0
		_rear_slip_angle = 0.0
		for wheel: RollingWheel in _rolling_wheels:
			wheel.angular_speed = 0.0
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

	var brake_input: float = 1.0 if not controls_enabled and not is_destroyed() and not _is_being_towed else 0.0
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
	if not is_destroyed():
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
	_apply_contact_forces(delta, speed, steer_input, brake_input, handbrake_input, accelerate_input, burnout)
	if _contact_dust != null:
		_contact_dust.flush(delta)

	# Wheel rotation, where the model has wheels to turn.
	_roll_wheels(delta)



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
	handbrake: float, throttle: float, burnout: bool = false
) -> void:
	var basis: Basis = global_basis.orthonormalized()
	var planar_velocity: Vector3 = linear_velocity.slide(basis.y)
	var road_speed: float = planar_velocity.length()
	var lateral_speed: float = planar_velocity.dot(basis.x)
	var sideslip: float = atan2(lateral_speed, maxf(speed, SLIP_SPEED_FLOOR))
	var speed_factor: float = smoothstep(4.0, 11.0, road_speed)
	var sliding: float = smoothstep(0.18, 1.2, absf(sideslip)) * speed_factor

	# A brief brake application initiates rear breakaway. Once sliding, power
	# and slip at the rear contact patches can sustain it through the exit.
	var handbrake_slip: float = handbrake * smoothstep(0.5, 3.2, road_speed)
	var power_slip: float = (
		throttle * _handling.power_slide_strength * speed_factor
		* smoothstep(0.20, 0.72, _rear_slip_angle)
		* smoothstep(-1.0, 2.0, speed)
	)
	var slip_target: float = maxf(handbrake_slip, power_slip)
	var countersteering: bool = steer_input * lateral_speed > 0.0 and speed > 0.0
	var recovery: float = _handling.grip_recovery_speed * lerpf(1.0, 0.30, sliding)
	if countersteering:
		recovery *= 1.0 + _handling.drift_assist_strength * (1.0 - throttle) * sliding
	var slip_rate: float = HANDBRAKE_SLIP_RATE if handbrake_slip > _rear_slip else recovery
	_rear_slip = lerpf(_rear_slip, slip_target, 1.0 - exp(-slip_rate * delta))
	var rear_grip_scale: float = 1.0 - _handling.handbrake_grip_reduction * _rear_slip

	_update_steering(delta, steer_input, road_speed, handbrake, sideslip, countersteering)

	var drive: float = 0.0 if is_destroyed() else drivetrain.get_wheel_force() * _damage.power_fraction()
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
	var locked_grip: float = lerpf(1.0, _handling.drifting_handbrake_drag, smoothstep(0.9, 6.5, road_speed))
	var rear_brake_grip: float = lerpf(1.0, locked_grip, handbrake * _rear_slip)
	var rolling_force: float = mass * GRAVITY * _handling.rolling_resistance_coefficient
	var drag: float = 0.5 * AIR_DENSITY * _handling.drag_coefficient * _handling.frontal_area
	apply_central_force(-linear_velocity * linear_velocity.length() * drag)

	_apply_axle(
		0, basis, front_axle, _handling.front_tire_grip,
		drive * front_drive_share, front_brake, 1.0, rolling_force,
		_handling.front_weight_distribution, delta
	)
	_rear_slip_angle = _apply_axle(
		2, basis, rear_axle, _handling.rear_tire_grip * rear_grip_scale,
		drive * (1.0 - front_drive_share) * (1.0 - handbrake),
		rear_brake, rear_brake_grip, rolling_force,
		1.0 - _handling.front_weight_distribution, delta
	)


func _update_steering(
	delta: float, input: float, speed: float, handbrake: float, sideslip: float, countersteering: bool
) -> void:
	var road_blend: float = smoothstep(3.0, 18.0, speed)
	var parking: float = 1.0 - smoothstep(2.5, 8.0, speed)
	var drift_response: float = _rear_slip * smoothstep(3.0, 11.0, speed)
	var drift_travel: float = drift_response * smoothstep(0.15, 0.75, absf(sideslip))
	var highway: float = smoothstep(8.0, _handling.full_speed_steering_limit, speed)
	var ordinary_lock: float = _handling.maximum_steering_angle * lerpf(
		1.0, _handling.highway_steering_lock, highway * (1.0 - drift_travel)
	)
	var lock: float = deg_to_rad(minf(
		ordinary_lock + _handling.parking_steering_extra * parking
		+ _handling.handbrake_steering_extra * handbrake * (1.0 - smoothstep(3.0, 7.0, speed))
		+ _handling.drift_steering_angle * drift_travel, 85.0
	))
	var target: float = -input * lock

	if countersteering:
		var tangent: float = clampf(-sideslip, -lock, lock)
		if absf(tangent) > absf(target):
			target = lerpf(target, tangent, _handling.drift_assist_strength * drift_travel)

	if is_zero_approx(input):
		# Return quickly from full lock and ease into center.
		var step: float = deg_to_rad(_handling.steering_centering_speed) * delta
		_steering_angle = move_toward(_steering_angle, 0.0, step * lerpf(
			0.26, 1.0, smoothstep(0.0, deg_to_rad(20.0), absf(_steering_angle))
		))
	else:
		var reversing_lock: bool = target * _steering_angle < 0.0
		var rack_position: float = clampf(absf(_steering_angle) / lock, 0.0, 1.0)
		var build: float = lerpf(0.83, 1.42, smoothstep(0.04, 0.54, rack_position))
		var precision: float = lerpf(1.0, _handling.road_steering_response, road_blend)
		var rate: float = _handling.steering_input_speed * build * precision
		if reversing_lock:
			rate = maxf(rate, _handling.steering_input_speed * 1.30)
		if countersteering or reversing_lock:
			rate *= lerpf(1.0, _handling.drift_countersteer_rate, drift_response)
		rate *= 1.0 + handbrake * 0.20
		_steering_angle = move_toward(_steering_angle, target, deg_to_rad(rate) * delta)

	_front_steering_angles = Vector2(_steering_angle, _steering_angle)
	if is_zero_approx(_steering_angle):
		return

	# At parking speeds both front wheels point toward the same turning center.
	# Blend toward parallel steering in a slide, when that center no longer
	# describes the direction of travel and countersteering needs both tires.
	var wheelbase: float = absf(rear_axle.z - front_axle.z)
	var radius: float = wheelbase / tan(absf(_steering_angle))
	var ackermann: float = _handling.ackermann_strength * (1.0 - road_blend) * (1.0 - drift_travel)
	for side in 2:
		var lateral: float = (float(side) * 2.0 - 1.0) * front_axle.x
		var wheel_radius: float = maxf(radius + signf(_steering_angle) * lateral, wheelbase * 0.13)
		var angle: float = signf(_steering_angle) * atan2(wheelbase, wheel_radius)
		_front_steering_angles[side] = lerpf(_steering_angle, angle, ackermann)


func _apply_axle(
	first_wheel: int, basis: Basis, axle: Vector3, grip: float,
	drive: float, brake: float, brake_grip: float, rolling_force: float, weight_share: float, delta: float
) -> float:
	var corner_weight: float = mass * GRAVITY * weight_share * 0.5
	var left: WheelContact = null if _missing_wheels.has(first_wheel) else _sample_wheel(basis, axle, -1.0, corner_weight)
	var right: WheelContact = null if _missing_wheels.has(first_wheel + 1) else _sample_wheel(basis, axle, 1.0, corner_weight)

	# The bar transfers load across the axle. Clamp the transfer to the load
	# available at the inside wheel so it cannot pull the car toward the road.
	if left != null and right != null:
		var transfer: float = (left.compression - right.compression) * _handling.anti_roll_stiffness
		transfer = clampf(transfer, -left.load_n, right.load_n)
		left.load_n += transfer
		right.load_n -= transfer

	var rear: bool = first_wheel == 2
	var contacts: Array[WheelContact] = [left, right]
	var left_loaded: bool = left != null and left.load_n > 0.0
	var right_loaded: bool = right != null and right.load_n > 0.0
	var slip_sum: float = 0.0
	var load_sum: float = 0.0
	for side in contacts.size():
		var index: int = first_wheel + side
		var wheel: RollingWheel = _rolling_wheels[index]
		var contact: WheelContact = contacts[side]
		var drive_share: float = 0.5
		if left_loaded != right_loaded:
			var loaded: bool = left_loaded if side == 0 else right_loaded
			drive_share = _handling.single_contact_drive_share if loaded else (
				1.0 - _handling.single_contact_drive_share
			)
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
			wheel.step(delta, _handling.wheel_radius, _handling.wheel_inertia, drive * drive_share, brake * 0.5)
			_tire_effects.leave_ground(index)
			continue

		if _contact_dust != null:
			_contact_dust.record_wheel(
				index, global_position + contact.offset, contact.normal, contact.collider,
				contact.velocity, contact.load_n / corner_weight
			)
		var steer: float = 0.0 if rear else _front_steering_angles[side]
		var heading: Vector3 = -basis.z.rotated(basis.y, steer)
		var slip: float = _apply_wheel(
			index, rear, contact, heading, grip, drive * drive_share, brake, brake_grip, rolling_force, weight_share, delta
		)
		slip_sum += absf(slip) * contact.load_n
		load_sum += contact.load_n
	return slip_sum / maxf(load_sum, 1.0)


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
	var damping: float = _handling.suspension_rebound if suspension_speed > 0.0 else (
		_handling.suspension_damping
	)
	# Square bumps can produce a large one-tick velocity spike. Cap the damper
	# contribution and leave the progressive spring to support hard landings.
	var damper_force: float = minf(-suspension_speed * damping, corner_weight * _handling.compression_damping_limit)
	contact.load_n = clampf(
		stiffness * contact.compression + bump_stop + damper_force,
		0.0, corner_weight * SUSPENSION_LOAD_LIMIT
	)
	return contact


func _apply_wheel(
	wheel_index: int, rear: bool, contact: WheelContact, heading: Vector3, grip: float,
	drive: float, brake: float, brake_grip: float, rolling_force: float, weight_share: float, delta: float
) -> float:
	var forward: Vector3 = heading.slide(contact.normal).normalized()
	var lateral: Vector3 = forward.cross(contact.normal)
	var speed: float = contact.velocity.dot(forward)
	var lateral_speed: float = contact.velocity.dot(lateral)
	var local_speed: float = contact.velocity.slide(contact.normal).length()
	var angle_floor: float = lerpf(1.65, SLIP_SPEED_FLOOR, smoothstep(2.0, 5.0, local_speed))
	var slip: float = atan2(lateral_speed, maxf(absf(speed), angle_floor))
	# Sliding rubber loses cornering force beyond the peak. With increasing
	# throttle or brake, the same contact patch also has less room for cornering.
	var breakaway: float = smoothstep(PEAK_SLIP, SLIDING_SLIP, absf(slip))
	# At parking and hairpin speeds a steep angle on its own is not a fast
	# skid. Use patch speed as well so the outside tire can still bite.
	breakaway *= lerpf(
		smoothstep(0.65, 7.0, absf(lateral_speed)), 1.0, smoothstep(9.0, 18.0, local_speed)
	)
	var corner_mass: float = mass * weight_share * 0.5
	var corner_weight: float = corner_mass * GRAVITY
	var load_factor: float = clampf(pow(
		maxf(contact.load_n / corner_weight, 0.25), -_handling.tire_load_sensitivity
	), 0.82, 1.15)
	var lateral_capacity: float = maxf(
		contact.load_n * load_factor * grip * (1.0 - _handling.lateral_traction_loss * breakaway), 0.01
	)
	var side_force: float = lateral_capacity * tanh(-2.0 * _handling.lateral_grip * slip)
	var radius: float = _handling.wheel_radius
	var wheel: RollingWheel = _rolling_wheels[wheel_index]
	var hold: float = 1.0 - smoothstep(0.1, 0.6, contact.velocity.length())
	var slope_support: float = _handling.cross_slope_support * (1.0 - smoothstep(0.05, 0.30, absf(slip)))
	slope_support *= 1.0 - _rear_slip
	if brake > 0.0:
		slope_support = maxf(slope_support, hold)
	side_force -= Vector3.DOWN.dot(lateral) * minf(corner_weight, contact.load_n) * slope_support
	side_force = clampf(side_force, -lateral_capacity, lateral_capacity)

	# The rear can transmit engine torque with less lateral bite during a
	# powerslide. All three regimes still share a finite contact patch.
	var lateral_budget: float = lateral_capacity
	if rear:
		lateral_budget = lerpf(
			lateral_capacity, maxf(lateral_capacity, contact.load_n),
			_rear_slip * _handling.drift_drive_grip
		)
	var side_use: float = clampf(side_force / lateral_budget, -0.95, 0.95)
	var longitudinal_capacity: float = (
		contact.load_n * load_factor * _handling.longitudinal_grip * brake_grip * sqrt(1.0 - side_use * side_use)
	)
	var stiffness: float = LONGITUDINAL_STIFFNESS * contact.load_n / maxf(absf(speed), SLIP_SPEED_FLOOR)
	var rolling_fade: float = clampf(absf(speed) / maxf(_handling.rolling_epsilon, 0.001), 0.0, 1.0)
	var rolling_torque: float = rolling_force * weight_share * 0.5 * rolling_fade * radius
	var transmitted: float = wheel.step(
		delta, radius, _handling.wheel_inertia, drive, brake * 0.5 + rolling_torque,
		speed, stiffness, longitudinal_capacity
	)
	if brake > 0.0 and is_zero_approx(wheel.angular_speed):
		transmitted = clampf(
			transmitted - Vector3.DOWN.dot(forward) * corner_weight * hold,
			-longitudinal_capacity, longitudinal_capacity
		)
	var tire_force: Vector3 = forward * transmitted + lateral * side_force
	apply_force(contact.normal * contact.load_n + tire_force, contact.offset)

	var wheel_speed: float = wheel.angular_speed * radius
	_tire_effects.update_wheel(
		wheel_index, global_position + contact.offset, contact.normal, contact.velocity, slip,
		lateral_speed, speed, wheel_speed, contact.load_n / (corner_mass * GRAVITY),
		contact.collider, delta
	)
	return slip


## Called by the driver's seat when the player enters or leaves. Nothing in the
## drivetrain is touched here, so the engine keeps whatever state it had: it
## idles on after the player walks away if it was running, and stays off if it
## was off. Only the keys stop reaching it.
func set_controls_enabled(value: bool) -> void:
	controls_enabled = value and not is_destroyed()


## Releases the parked brake while the vehicle is connected to a tow bar.
func set_being_towed(value: bool) -> void:
	_is_being_towed = value


func apply_damage(amount: float, point := Vector3.INF) -> void:
	_damage.take(amount, point)


func apply_bullet_damage(amount: float, point: Vector3, normal: Vector3) -> void:
	_damage.bullet(amount, point, normal)


func get_damage_stage() -> int:
	return _damage.stage if _damage != null else VehicleDamage.Stage.MINOR


func is_destroyed() -> bool:
	return get_damage_stage() == VehicleDamage.Stage.DESTROYED


func on_vehicle_destroyed() -> void:
	set_controls_enabled(false)
	_reset_requested = false
	_manual_recovery.cancel(self)
	if drivetrain.is_engine_running():
		drivetrain.toggle_engine()
	drivetrain.reset_motion()
	engine_audio.stop()


func take_wreck_wheel(index: int) -> Dictionary:
	for visual: WheelVisual in _wheel_visuals:
		if visual.index != index or not is_instance_valid(visual.node):
			continue
		var data := {
			"node": visual.node,
			"center": visual.node.to_global(visual.pivot),
			"radius": _handling.wheel_radius
		}
		_missing_wheels[index] = true
		_wheel_visuals.erase(visual)
		return data
	return {}
