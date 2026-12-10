extends RigidBody3D

const KMH_PER_MS: float = 3.6
## Air density at sea level, in kg/m³.
const AIR_DENSITY: float = 1.225
## Matches Godot's default 3D gravity, which the project does not override.
const GRAVITY: float = 9.8

@export var acceleration: float = 30.0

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

@export_group("Occupancy")
## Set by the driver's seat. While false the car still simulates - engine, idle,
## audio and dashboard keep running - but every driving input is ignored and the
## brake is held, so a car left idling stays where it was parked.
@export var controls_enabled: bool = true

## Chassis values, copied from `stats` when the car enters the tree. They keep
## the names and the defaults they had as exports, so a car with no resource
## still drives exactly as before.
var steering_force: float = 20000.0
var steering_max_yaw_rate: float = 1.2
var steering_full_yaw_speed: float = 6.0
var lateral_grip: float = 3.0
var brake_force: float = 9000.0
var rolling_resistance_coefficient: float = 0.015
var drag_coefficient: float = 0.30
var frontal_area: float = 1.5
var rolling_epsilon: float = 0.1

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

	# A parked car writes the labels once, so the panel reads 0 / N / 0 instead of
	# being blank while the player is on foot. Both cars write the same values at
	# rest, so the order they load in does not matter.
	update_dashboard()


## Copies the chassis configuration onto the body. Called when the car enters
## the tree, so the physics loop reads plain floats; call it again after
## swapping `stats` at runtime. A car with no resource keeps the defaults
## declared above rather than erroring every frame.
func apply_stats() -> void:
	if stats == null:
		push_warning(
			"carscript: %s has no VehicleStats; using built-in chassis defaults." % name
		)
		return

	mass = stats.mass
	steering_force = stats.steering_force
	steering_max_yaw_rate = stats.max_steering_yaw_rate
	steering_full_yaw_speed = stats.steering_full_yaw_speed
	lateral_grip = stats.lateral_grip
	brake_force = stats.brake_force
	rolling_resistance_coefficient = stats.rolling_resistance_coefficient
	drag_coefficient = stats.drag_coefficient
	frontal_area = stats.frontal_area
	rolling_epsilon = stats.rolling_epsilon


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
	var brake_input := Input.get_action_strength("brake")

	# Nobody is in the seat: the car is parked. The engine keeps its state and the
	# drivetrain keeps simulating, but no key reaches them. The clutch is held in
	# so a car left in gear cannot creep away, and the brake holds the car.
	if not controls_enabled:
		accelerate_input = 0.0
		reverse_input = 0.0
		clutch_input = 1.0
		brake_input = 1.0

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

	drivetrain.update(delta, accelerate_input, reverse_input, clutch_input, speed)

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

	# Drivetrain force
	_apply_drivetrain_force(drivetrain.get_wheel_force(), brake_input)

	# Steering
	_apply_steering(speed)

	# Wheel rotation, where the model has wheels to turn.
	_roll_wheels(speed, delta)

	# Dashboard. Every vehicle in the level shares the same labels, so only the
	# car the player is sitting in writes them; a parked car would otherwise
	# overwrite the readout of the one being driven.
	if controls_enabled:
		update_dashboard()


## Steering as a yaw-rate target rather than a constant torque: a fixed torque
## keeps accelerating the body's rotation at 1200 kg and the car spins, and it
## cannot stop the spin once the key is released. With no steering input the
## target is zero, so the same term damps any rotation the car picked up.
func _apply_steering(speed: float) -> void:
	var steer_axis: float = 0.0
	if controls_enabled:
		steer_axis = Input.get_axis("steer_left", "steer_right")
	var speed_factor: float = clampf(absf(speed) / steering_full_yaw_speed, 0.0, 1.0)
	var target_yaw_rate: float = -steer_axis * steering_max_yaw_rate * speed_factor
	var yaw_rate: float = angular_velocity.dot(Vector3.UP)

	apply_torque(Vector3.UP * (target_yaw_rate - yaw_rate) * steering_force)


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


## The only place the drivetrain pushes the car. The drive force arrives already
## signed along the forward axis (negative for over-rev braking), and the
## resistance and grip forces are computed here from the body's mass and speed.
## Replacing this body is the whole VehicleBody3D migration.
func _apply_drivetrain_force(drive_force_n: float, brake_input: float) -> void:
	var forward: Vector3 = -global_transform.basis.z
	var speed: float = linear_velocity.dot(forward)

	# Above maximum speed the drive force is suppressed, but resistance still
	# acts, so the car slows down instead of being held at its speed.
	if absf(speed) >= drivetrain.max_speed / KMH_PER_MS:
		drive_force_n = 0.0

	var total_force: Vector3 = forward * (
		drive_force_n + _calculate_resistance_force(speed) + _calculate_brake_force(speed, brake_input)
	)
	total_force += _calculate_lateral_grip_force(forward, speed)

	if total_force.is_zero_approx():
		return

	apply_central_force(total_force)


## Tyre grip in place of wheel contact: damps the velocity component across the
## car's heading, so turning the car actually changes where it goes. It acts
## only across the heading, so it cannot slow the car down the road.
func _calculate_lateral_grip_force(forward: Vector3, speed: float) -> Vector3:
	var lateral_velocity: Vector3 = linear_velocity - forward * speed
	lateral_velocity.y = 0.0

	return -lateral_velocity * (mass * lateral_grip)


## Rolling resistance and air drag, signed along the forward axis: negative while
## the car moves forward, because both oppose travel.
func _calculate_resistance_force(speed: float) -> float:
	var rolling_fade: float = clampf(absf(speed) / rolling_epsilon, 0.0, 1.0)
	var rolling_n: float = rolling_resistance_coefficient * mass * GRAVITY * rolling_fade
	var drag_n: float = 0.5 * AIR_DENSITY * drag_coefficient * frontal_area * speed * absf(speed)

	var resistance_n: float = -signf(speed) * rolling_n - drag_n

	# Never decelerate through a standstill within one physics step.
	var momentum_per_step: float = mass * absf(speed) / get_physics_process_delta_time()

	return clampf(resistance_n, -momentum_per_step, momentum_per_step)


## Brake force opposing travel. It fades out near a standstill and is never
## larger than the momentum available in one step, because 9000 N at 0.1 m/s
## would otherwise reverse the car within a single physics frame.
func _calculate_brake_force(speed: float, brake_input: float) -> float:
	if brake_input <= 0.0:
		return 0.0

	var fade: float = clampf(absf(speed) / rolling_epsilon, 0.0, 1.0)
	var brake_n: float = brake_force * brake_input * fade
	var momentum_per_step: float = mass * absf(speed) / get_physics_process_delta_time()

	return -signf(speed) * minf(brake_n, momentum_per_step)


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
