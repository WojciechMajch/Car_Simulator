extends RigidBody3D

const KMH_PER_MS: float = 3.6

@export var acceleration: float = 30.0
@export var steering_force: float = 5.0

@export var drivetrain: Drivetrain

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


## The only place the drivetrain pushes the car. Replacing this body is the
## whole VehicleBody3D migration.
func _apply_drivetrain_force(force_n: float) -> void:
	if is_zero_approx(force_n):
		return

	var forward := -global_transform.basis.z
	var speed := linear_velocity.dot(forward)

	# Apply force only below maximum speed
	if absf(speed) >= drivetrain.max_speed / KMH_PER_MS:
		return

	apply_central_force(forward * drivetrain.get_force_direction() * force_n)


func update_dashboard() -> void:
	var speed := linear_velocity.length() * KMH_PER_MS
	
	rpm_label.text = "RPM: %d" % int(drivetrain.get_engine_rpm())
	gear_label.text = "GEAR: " + drivetrain.get_gear_name()
	speed_label.text = "SPEED: %d km/h" % int(speed)
