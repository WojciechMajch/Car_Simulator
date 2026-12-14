class_name PlayerCamera
extends Camera3D
## Eye-level camera that hands the viewport back to the existing driving camera.

@export var target: Node3D
@export_range(0.001, 0.012, 0.0001) var mouse_sensitivity: float = 0.0022
@export var eye_height: float = 1.59
@export var bob_amount: float = 0.016

var active: bool = true
var aim_weight: float = 0.0
var recoil: float = 0.0
var look_sway := Vector2.ZERO
var motion_bob := Vector2.ZERO
var landing_motion: float = 0.0

var _look := Vector2.ZERO
var _smooth_look := Vector2.ZERO
var _phase: float = 0.0
var _base_fov: float
var _was_grounded: bool = false


func _ready() -> void:
	_base_fov = fov
	near = 0.035
	_place_at_eyes()


func _unhandled_input(event: InputEvent) -> void:
	if not active or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var motion: Vector2 = event.screen_relative * mouse_sensitivity * lerpf(1.0, 0.65, aim_weight)
		_look.x -= motion.x
		_look.y = clampf(_look.y - motion.y, -1.43, 1.43)
		look_sway = (look_sway + motion).limit_length(0.09)


func _process(delta: float) -> void:
	if not active:
		return

	var player := target as PlayerController
	var speed: float = player.velocity.slide(Vector3.UP).length()
	var grounded: bool = player.is_on_floor()
	var weight: float = clampf(speed / player.walk_speed, 0.0, 1.4) if grounded else 0.0
	_phase += delta * speed * 2.15
	var bob := Vector2(sin(_phase * 0.5), cos(_phase)) * weight
	motion_bob = motion_bob.lerp(bob, 1.0 - exp(-10.0 * delta))
	if grounded and not _was_grounded:
		landing_motion = 0.045
	_was_grounded = grounded
	landing_motion *= exp(-11.0 * delta)
	look_sway *= exp(-12.0 * delta)
	recoil *= exp(-10.0 * delta)
	_smooth_look = _smooth_look.lerp(_look, 1.0 - exp(-34.0 * delta))
	fov = lerpf(fov, _base_fov - aim_weight * 12.0, 1.0 - exp(-12.0 * delta))
	_place_at_eyes()


func _place_at_eyes() -> void:
	if target == null:
		return
	rotation = Vector3(_smooth_look.y + recoil, _smooth_look.x, 0.0)
	var bob_scale: float = bob_amount * lerpf(1.0, 0.4, aim_weight)
	global_position = target.global_position + Vector3.UP * (
		eye_height + motion_bob.y * bob_scale - landing_motion
	) + global_basis.x * motion_bob.x * bob_scale



func prepare_exit(heading: Vector3) -> void:
	var forward: Vector3 = heading.slide(Vector3.UP)
	if forward.length_squared() > 0.001:
		_look.x = atan2(-forward.x, -forward.z)
	_look.y = 0.0
	_smooth_look = _look


func set_active(value: bool) -> void:
	active = value
	var equipment := get_node_or_null(^"Equipment") as PlayerEquipment
	if equipment != null:
		equipment.set_on_foot(value)
	if value:
		aim_weight = 0.0
		recoil = 0.0
		landing_motion = 0.0
		motion_bob = Vector2.ZERO
		fov = _base_fov
		_place_at_eyes()
		make_current()
