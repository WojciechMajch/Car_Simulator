
extends RigidBody3D

@export var acceleration: float = 30.0
@export var steering_force: float = 5.0
@export var wheel_radius: float = 0.35

@export var max_engine_force: float = 1800.0
@export var idle_rpm: float = 900.0
@export var redline_rpm: float = 6500.0
@export var rpm_response: float = 3.0
@export var max_speed: float = 180.0

@export var gear_ratios: Array[float] = [-3.2, 0.0, 3.2, 2.1, 1.5, 1.2]
@export var final_drive: float = 3.9

var current_gear: int = 1
var clutch_pressed: bool = false

var engine_running: bool = false
var engine_rpm: float = 0.0

@onready var wheel_front = $car_model/FBX_Root/Car/wheels/Symmetry_1/wheel
@onready var wheel_rear = $car_model/FBX_Root/Car/wheels/Symmetry_1_2/wheel_3

@onready var rpm_label = $"../Dashboard/panel/VBoxContainer/RPMlabel"
@onready var gear_label = $"../Dashboard/panel/VBoxContainer/Gearlabel"
@onready var speed_label = $"../Dashboard/panel/VBoxContainer/Speedlabel"


func _physics_process(delta):
	var forward = -global_transform.basis.z
	var speed = linear_velocity.dot(forward)

	clutch_pressed = Input.is_action_pressed("clutch")

	# Engine and gearbox
	if engine_running and not clutch_pressed and current_gear != 1:
		var throttle = 0.0

		if current_gear == 0:
			throttle = Input.get_action_strength("reverse")
		else:
			throttle = Input.get_action_strength("accelerate")

		var gear_ratio = gear_ratios[current_gear]

		var engine_force = throttle * max_engine_force
		engine_force *= abs(gear_ratio) / 3.2

		# Apply force only below maximum speed
		if abs(speed) < max_speed / 3.6:
			if current_gear == 0:
				apply_central_force(-forward * engine_force)
			else:
				apply_central_force(forward * engine_force)

	# Steering
	if Input.is_action_pressed("steer_left") and abs(speed) > 0.5:
		apply_torque(Vector3.UP * steering_force)

	if Input.is_action_pressed("steer_right") and abs(speed) > 0.5:
		apply_torque(Vector3.UP * -steering_force)

	# Wheel rotation
	var rotation_amount = speed * delta / wheel_radius
	wheel_front.rotate_x(rotation_amount)
	wheel_rear.rotate_x(rotation_amount)

	# Dashboard
	update_dashboard()


func _input(event):
	# Engine ignition
	if event.is_action_pressed("engine_start_stop") and not event.is_echo():
		engine_running = not engine_running

	# Gear shifting requires clutch
	if Input.is_action_pressed("clutch"):
		if event.is_action_pressed("shift_up") and not event.is_echo():
			current_gear = min(current_gear + 1, gear_ratios.size() - 1)

		if event.is_action_pressed("shift_down") and not event.is_echo():
			current_gear = max(current_gear - 1, 0)


func update_dashboard():
	var speed = linear_velocity.length() * 3.6

	var gear_names = ["R", "N", "1", "2", "3", "4"]
	var gear_name = gear_names[current_gear]

	var throttle = Input.get_action_strength("accelerate")

	if engine_running:
		if clutch_pressed or current_gear == 1:
			# Engine can rev freely when clutch is pressed or in neutral
			engine_rpm = 900.0 + throttle * 5500.0
		else:
			# RPM follows wheel speed and selected gear
			var wheel_rpm = (abs(linear_velocity.dot(-global_transform.basis.z)) / wheel_radius) * 60.0 / TAU
			engine_rpm = wheel_rpm * abs(gear_ratios[current_gear]) * final_drive

		engine_rpm = clamp(engine_rpm, 900.0, 7000.0)
	else:
		engine_rpm = 0.0

	rpm_label.text = "RPM: %d" % int(engine_rpm)
	gear_label.text = "GEAR: " + gear_name
	speed_label.text = "SPEED: %d km/h" % int(speed)
