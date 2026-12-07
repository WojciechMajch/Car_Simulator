class_name DrivingCamera
extends Camera3D

@export var target: Node3D
@export var offset: Vector3 = Vector3(0.0, 3.0, 6.0)
@export var follow_speed: float = 8.0
@export var look_ahead: Vector3 = Vector3(0.0, 1.0, 0.0)

## False while the player is on foot and the walking camera is current.
var active: bool = true

## Set on activation so the camera snaps behind the car instead of sweeping in
## from wherever it was left while the player was walking.
var _snap: bool = true

func _ready() -> void:
	# A camera placed under a vehicle follows its parent unless told otherwise, so
	# every vehicle can carry its own chase camera without scene wiring.
	if target == null and get_parent() is Node3D:
		target = get_parent() as Node3D


func _physics_process(delta: float) -> void:
	if not target or not active:
		return

	# Calculate the desired position behind the car based on its rotation
	var desired_position = target.global_transform * offset

	if _snap:
		global_position = desired_position
		_snap = false
	else:
		global_position = global_position.lerp(desired_position, follow_speed * delta)

	# Look slightly above the car's center
	look_at(target.global_position + look_ahead, Vector3.UP)


## Called by VehicleInteraction when the player takes or leaves the seat.
func set_active(value: bool) -> void:
	active = value

	if active:
		_snap = true
		make_current()
