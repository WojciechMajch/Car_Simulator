extends Camera3D

@export var target: Node3D
@export var offset: Vector3 = Vector3(0.0, 3.0, 6.0)
@export var follow_speed: float = 8.0
@export var look_ahead: Vector3 = Vector3(0.0, 1.0, 0.0)

func _physics_process(delta: float) -> void:
	if not target:
		return

	# Calculate the desired position behind the car based on its rotation
	var desired_position = target.global_transform * offset
	global_position = global_position.lerp(desired_position, follow_speed * delta)

	# Look slightly above the car's center
	look_at(target.global_position + look_ahead, Vector3.UP)
