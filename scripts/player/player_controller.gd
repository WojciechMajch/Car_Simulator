class_name PlayerController
extends CharacterBody3D
## On-foot movement for the player.
##
## Movement is relative to the walking camera's heading. The car reads its own
## action names, and this controller is switched off while the player sits in a
## seat, so only the subject the player is currently controlling reacts to the
## keys. The body is one capsule collider, so it stands on the terrain's trimesh
## colliders, the highway ground box and the tracks without extra code.

@export_group("Movement")
## Walking speed in m/s.
@export var walk_speed: float = 4.5
@export var run_speed: float = 7.2
@export var jump_speed: float = 4.5
## How quickly the horizontal velocity reaches `walk_speed`, in 1/s.
@export var acceleration: float = 14.0
## How quickly the body turns to face its heading, in 1/s.
@export var turn_speed: float = 12.0
## Multiplier on the project's gravity, which is left at its default.
@export var gravity_scale: float = 1.0

@export_group("References")
## The camera whose heading movement follows.
@export var camera: Camera3D
## Disabled while the player is seated, so the seated body cannot push the car
## it is sitting in.
@export var collision_shape: CollisionShape3D

## False while the player is seated in a vehicle: no input, no collision, no
## motion and no visible body. Set by VehicleInteraction.
var active: bool = true
var controls_locked: bool = false
## Scales walking and running while the player carries something heavy
## (set by PlayerEquipment from the inventory).
var carry_speed_factor: float = 1.0

@export var max_health := 100.0
@onready var health := max_health
var _respawn: Vector3

@export_group("Developer flight")
@export var flight_speed := 32.0
@export var flight_boost := 5.0
var flying := false


func apply_damage(amount: float) -> void:
	if not active or amount <= 0:
		return
	health = maxf(0, health - amount)
	if health <= 0:
		health = max_health
		teleport_to(_respawn)


func _capture_respawn() -> void:
	_respawn = global_position


func _ready() -> void:
	_capture_respawn.call_deferred()
	if camera == null:
		push_error("PlayerController: no camera assigned on %s." % name)
	if collision_shape == null:
		push_error("PlayerController: no collision shape assigned on %s." % name)


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and active and not controls_locked and event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_F4 and not event.alt_pressed:
			flying = not flying
			velocity = Vector3.ZERO
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not active:
		return

	if flying:
		velocity = Vector3.ZERO
		if not controls_locked:
			var move := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_backward")
			var direction := camera.global_basis * Vector3(move.x, 0, move.y)
			direction.y += Input.get_action_strength("foot_jump")
			var speed := flight_speed * (flight_boost if Input.is_action_pressed("foot_run") else 1.0)
			velocity = direction.limit_length() * speed
			move_and_slide()
		return

	if not is_on_floor():
		velocity += get_gravity() * (gravity_scale * delta)

	if controls_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if is_on_floor() and Input.is_action_just_pressed("foot_jump"):
		velocity.y = jump_speed

	var speed_limit: float = (run_speed if Input.is_action_pressed("foot_run") else walk_speed) * carry_speed_factor
	var direction: Vector3 = _get_camera_relative_direction()
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var blend: float = clampf(acceleration * delta, 0.0, 1.0)
	horizontal = horizontal.lerp(direction * speed_limit, blend)

	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()

	if direction.length_squared() > 0.0:
		var target_yaw: float = atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


## WASD in the walking camera's frame, flattened onto the ground plane, so
## looking up or down never changes where the player walks.
func _get_camera_relative_direction() -> Vector3:
	var input_direction: Vector2 = Input.get_vector(
		"walk_left", "walk_right", "walk_forward", "walk_backward"
	)
	if input_direction.is_zero_approx():
		return Vector3.ZERO

	var heading: Basis = global_transform.basis
	if camera != null:
		heading = camera.global_transform.basis

	var forward: Vector3 = -heading.z
	forward.y = 0.0
	var right: Vector3 = heading.x
	right.y = 0.0

	if forward.is_zero_approx() or right.is_zero_approx():
		return Vector3.ZERO

	var direction: Vector3 = (
		right.normalized() * input_direction.x - forward.normalized() * input_direction.y
	)

	return direction.normalized()


## Called by VehicleInteraction when the player enters or leaves a vehicle. The
## body stops existing as a physics actor while seated, so it cannot collide
## with the car it is inside, and its hidden mesh cannot be seen through it.
func set_active(value: bool) -> void:
	active = value
	flying = false
	visible = value
	set_physics_process(value)
	velocity = Vector3.ZERO

	if collision_shape != null:
		collision_shape.set_deferred("disabled", not value)


## Places the player somewhere new, used when leaving a vehicle.
func teleport_to(target_position: Vector3) -> void:
	flying = false
	global_position = target_position
	velocity = Vector3.ZERO
