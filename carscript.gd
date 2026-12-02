extends RigidBody3D

const KMH_PER_MS: float = 3.6
## Air density at sea level, in kg/m³.
const AIR_DENSITY: float = 1.225
## Matches Godot's default 3D gravity, which the project does not override.
const GRAVITY: float = 9.8

@export var acceleration: float = 30.0
@export var steering_force: float = 5.0

@export var drivetrain: Drivetrain

@export_group("Resistance")
## Rolling resistance as a fraction of the car's weight.
@export var rolling_resistance_coefficient: float = 0.015
## Aerodynamic drag coefficient, dimensionless.
@export var drag_coefficient: float = 0.30
## Frontal area in square metres.
@export var frontal_area: float = 1.5
## Below this speed rolling resistance fades out, so it cannot push a
## stationary car backwards or make it oscillate around zero.
@export var rolling_epsilon: float = 0.1

@onready var wheel_front: Node3D = $car_model/FBX_Root/Car/wheels/Symmetry_1/wheel
@onready var wheel_rear: Node3D = $car_model/FBX_Root/Car/wheels/Symmetry_1_2/wheel_3

@onready var rpm_label: Label = $"../Dashboard/panel/VBoxContainer/RPMlabel"
@onready var gear_label: Label = $"../Dashboard/panel/VBoxContainer/Gearlabel"
@onready var speed_label: Label = $"../Dashboard/panel/VBoxContainer/Speedlabel"


func _physics_process(delta: float) -> void:
	var forward := -global_transform.basis.z
	var speed := linear_velocity.dot(forward)

	# Read input once per frame; the coordinator owns what it means.
	var accelerate_input := Input.get_action_strength("accelerate")
	var reverse_input := Input.get_action_strength("reverse")
	var clutch_input := Input.get_action_strength("clutch")

	if Input.is_action_just_pressed("engine_start_stop"):
		drivetrain.toggle_engine()

	if Input.is_action_just_pressed("shift_up"):
		drivetrain.request_shift(1)

	if Input.is_action_just_pressed("shift_down"):
		drivetrain.request_shift(-1)

	drivetrain.update(delta, accelerate_input, reverse_input, clutch_input, speed)

	# Drivetrain force
	_apply_drivetrain_force(drivetrain.get_wheel_force())

	# Steering
	if Input.is_action_pressed("steer_left") and absf(speed) > 0.5:
		apply_torque(Vector3.UP * steering_force)

	if Input.is_action_pressed("steer_right") and absf(speed) > 0.5:
		apply_torque(Vector3.UP * -steering_force)

	# Wheel rotation
	var rotation_amount := speed * delta / drivetrain.wheel_radius
	wheel_front.rotate_x(rotation_amount)
	wheel_rear.rotate_x(rotation_amount)

	# Dashboard
	update_dashboard()


## The only place the drivetrain pushes the car. The drive force arrives already
## signed along the forward axis (negative for over-rev braking), and the
## resistance forces are computed here from the body's mass and speed. Replacing
## this body is the whole VehicleBody3D migration.
func _apply_drivetrain_force(drive_force_n: float) -> void:
	var forward: Vector3 = -global_transform.basis.z
	var speed: float = linear_velocity.dot(forward)

	# Above maximum speed the drive force is suppressed, but resistance still
	# acts, so the car slows down instead of being held at its speed.
	if absf(speed) >= drivetrain.max_speed / KMH_PER_MS:
		drive_force_n = 0.0

	var total_force_n: float = drive_force_n + _calculate_resistance_force(speed)
	if is_zero_approx(total_force_n):
		return

	apply_central_force(forward * total_force_n)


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


func update_dashboard() -> void:
	var speed := linear_velocity.length() * KMH_PER_MS
	
	rpm_label.text = "RPM: %d" % int(drivetrain.get_engine_rpm())
	gear_label.text = "GEAR: " + drivetrain.get_gear_name()
	speed_label.text = "SPEED: %d km/h" % int(speed)
