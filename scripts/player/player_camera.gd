class_name PlayerCamera
extends Camera3D
## Third-person orbit camera used while the player is on foot.
##
## Mouse motion turns the orbit - yaw around the player, pitch clamped between
## `min_pitch_degrees` and `max_pitch_degrees` - and the camera lags behind its
## target with a fixed follow speed. There is no spring arm, so a wall or a cliff
## between the player and the camera is not pushed away; see the design notes.
##
## The camera only moves while `active`, and only the interaction controller
## switches it, so the driving camera is never current at the same time.

@export_group("Orbit")
## Node the camera orbits, normally the player.
@export var target: Node3D
## Distance from the pivot, in m.
@export var distance: float = 4.5
## Height of the pivot above the target's origin, in m.
@export var pivot_height: float = 1.5
## How quickly the camera catches up with the orbit position, in 1/s.
@export var follow_speed: float = 14.0
## Pitch at start and after re-activation, in degrees. Negative looks down.
@export var start_pitch_degrees: float = -12.0

@export_group("Look")
## Radians of rotation per pixel of mouse motion.
@export var mouse_sensitivity: float = 0.0022
@export var min_pitch_degrees: float = -70.0
@export var max_pitch_degrees: float = 25.0

## False while the player is driving: the orbit stops moving and the vehicle
## camera is the current one.
var active: bool = true

var _yaw: float = 0.0
var _pitch: float = 0.0
## Set on activation so the camera snaps to its orbit instead of sweeping to it
## from wherever it was left.
var _snap: bool = true


func _ready() -> void:
	if target == null:
		push_error("PlayerCamera: no target assigned on %s." % name)

	_pitch = deg_to_rad(start_pitch_degrees)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if not (event is InputEventMouseMotion):
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	_yaw -= motion.relative.x * mouse_sensitivity
	_pitch = clampf(
		_pitch - motion.relative.y * mouse_sensitivity,
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)


func _physics_process(delta: float) -> void:
	if not active or target == null:
		return

	var pivot: Vector3 = target.global_position + Vector3.UP * pivot_height
	var look_direction: Vector3 = Vector3(
		-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch)
	).normalized()
	var desired_position: Vector3 = pivot - look_direction * distance

	if _snap:
		global_position = desired_position
		_snap = false
	else:
		global_position = global_position.lerp(
			desired_position, clampf(follow_speed * delta, 0.0, 1.0)
		)

	look_at(pivot, Vector3.UP)


## Called by VehicleInteraction when the player leaves or enters a vehicle.
## Activation snaps to the orbit and takes the viewport; deactivation leaves the
## viewport to whichever camera the caller makes current next.
func set_active(value: bool) -> void:
	active = value

	if value:
		_snap = true
		make_current()
