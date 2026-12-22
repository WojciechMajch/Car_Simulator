class_name DrivingCamera
extends Camera3D
## Third-person chase camera for a vehicle.
##
## The camera orbits the car on two independent angles: `_yaw` is added to the
## car's own heading, so it turns the camera around the car, and `_pitch` only
## lifts the camera up or down. Pitch is clamped short of straight down, so no
## vertical movement can carry the camera over the car and leave it in front of
## it, and the camera's up vector never rolls over.
##
## The orbit is built around the world up axis from the car's heading alone: the
## car may pitch on a ramp or roll into a slide, and the camera still keeps its
## place behind it.
##
## `offset` describes the resting view - `z` is how far behind the car the
## camera sits and `y` how far above it - so the orbit radius and the starting
## pitch come from the offset and the view at rest is the one the scene asked
## for.

@export var target: Node3D
## Resting view from the car, in m. `x` is unused.
@export var offset: Vector3 = Vector3(0.0, 3.0, 6.0)
@export var follow_speed: float = 8.0
@export var look_ahead: Vector3 = Vector3(0.0, 1.0, 0.0)

@export_group("Orbit")
## Radians of orbit per pixel of mouse motion.
@export var mouse_sensitivity: float = 0.0022
## Lowest pitch in degrees: negative drops the camera below the car.
@export var min_pitch_degrees: float = -20.0
## Highest pitch in degrees, kept clear of straight down so looking almost
## straight at the car still leaves the view the right way up.
@export var max_pitch_degrees: float = 80.0

@export_group("Speed Feedback")
@export_range(0.0, 20.0, 0.1, "degrees") var speed_fov_increase: float = 9.0
@export_range(40.0, 350.0, 1.0, "suffix:km/h") var full_fov_speed: float = 240.0
@export_range(0.0, 2.0) var camera_movement_intensity: float = 1.0

## How far the camera stays off the ground or a wall it would sink into, in m.
const GROUND_CLEARANCE := 0.4

## False while the player is on foot and the walking camera is current.
var active: bool = true

## Orbit angles in radians. `_yaw` is relative to the car's heading, so 0 always
## means directly behind it.
var _yaw: float = 0.0
var _pitch: float = 0.0
## Orbit radius and resting pitch, both taken from `offset`.
var _distance: float = 1.0
var _rest_pitch: float = 0.0

## Set on activation so the camera snaps behind the car instead of sweeping in
## from wherever it was left while the player was walking.
var _snap: bool = true
var _rest_fov: float
var _last_velocity: Vector3
var _acceleration_offset: Vector3

func _ready() -> void:
	# A camera placed under a vehicle follows its parent unless told otherwise, so
	# every vehicle can carry its own chase camera without scene wiring.
	if target == null and get_parent() is Node3D:
		target = get_parent() as Node3D

	_rest_fov = fov
	_distance = maxf(Vector2(offset.z, offset.y).length(), 0.1)
	_rest_pitch = atan2(offset.y, offset.z)
	_pitch = _rest_pitch

func _unhandled_input(event: InputEvent) -> void:
	if not active or not (event is InputEventMouseMotion):
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	var motion: InputEventMouseMotion = event as InputEventMouseMotion

	# Horizontal motion turns the orbit around the car; vertical motion only
	# tilts it. `_pitch` is clamped, so the two never mix and the orbit can never
	# come round the other way because of the tilt.
	_yaw -= motion.relative.x * mouse_sensitivity
	_pitch = clampf(
		_pitch + motion.relative.y * mouse_sensitivity,
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)

func _physics_process(delta: float) -> void:
	if not target or not active:
		return

	# The car's heading with the car's own pitch and roll removed, so the orbit
	# stays level while the car climbs, dives or leans.
	var behind: Vector3 = Vector3(target.global_basis.z.x, 0.0, target.global_basis.z.z)
	if behind.length_squared() < 0.0001:
		behind = Vector3.BACK
	behind = behind.normalized().rotated(Vector3.UP, _yaw)

	var body := target as RigidBody3D
	var velocity: Vector3 = body.linear_velocity if body != null else Vector3.ZERO
	var speed_kmh: float = velocity.slide(Vector3.UP).length() * 3.6
	var widen: float = smoothstep(25.0, full_fov_speed, speed_kmh) * speed_fov_increase
	fov = lerpf(fov, _rest_fov + widen, 1.0 - exp(-4.0 * delta))
	if _snap:
		_last_velocity = velocity
		_acceleration_offset = Vector3.ZERO
	var acceleration: Vector3 = (velocity - _last_velocity) / delta
	_last_velocity = velocity
	var car_back: Vector3 = target.global_basis.z.slide(Vector3.UP).normalized()
	var surge: float = clampf(-acceleration.dot(car_back) * 0.030, -0.30, 0.26)
	var heave: float = clampf(-acceleration.y * 0.014, -0.18, 0.14)
	var feedback: Vector3 = (behind * surge + Vector3.UP * heave) * camera_movement_intensity
	_acceleration_offset = _acceleration_offset.lerp(feedback, 1.0 - exp(-7.0 * delta))

	# Yaw moves the camera around the ring, pitch moves it up and down that ring,
	# and both are applied to the same radius, so the horizontal angle is the same
	# at every pitch.
	var desired_position: Vector3 = target.global_position \
		+ behind * (_distance * cos(_pitch)) \
		+ Vector3.UP * (_distance * sin(_pitch)) + _acceleration_offset

	var focus := target.global_position + look_ahead
	# Keep the aiming point beyond the roof, including cars with low model origins.
	var mounts := target.get_node_or_null(^"Attachments")
	if mounts and mounts.has_weapons():
		focus = target.to_global(mounts.bounds.get_center()) + Vector3.UP * 0.6
		var pitch := clampf(_pitch - _rest_pitch + 0.41, -0.3, 1.3)
		desired_position = focus + (behind * cos(pitch) + Vector3.UP * sin(pitch)) * 8.6 + _acceleration_offset
	if _snap:
		global_position = desired_position
		_snap = false
	else:
		global_position = global_position.lerp(desired_position, 1.0 - exp(-follow_speed * delta))

	_keep_above_ground()

	# Look slightly above the car's center
	look_at(focus, Vector3.UP)


## Pulls the camera in front of the ground (or a wall) between it and the car,
## so a low orbit never looks from under the map.
func _keep_above_ground() -> void:
	# From the car's centre of mass: some car origins sit below the ground.
	var from: Vector3 = target.global_position + look_ahead
	var body := target as RigidBody3D
	if body != null:
		from = target.global_position + PhysicsServer3D.body_get_direct_state(body.get_rid()).center_of_mass
	var query := PhysicsRayQueryParameters3D.create(from, global_position)
	if body != null:
		query.exclude = [body.get_rid()]
		# Only what the car itself drives on and hits, not surface proxies.
		query.collision_mask = body.collision_mask
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * GROUND_CLEARANCE

	# A crest can pass under the lens without crossing the sight line. Leave
	# room for the near plane and the asphalt above the collision surface.
	query.from = global_position + Vector3.UP * GROUND_CLEARANCE
	query.to = global_position - Vector3.UP * GROUND_CLEARANCE
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not floor_hit.is_empty():
		global_position.y = (floor_hit["position"] as Vector3).y + GROUND_CLEARANCE


## Called by VehicleInteraction when the player takes or leaves the seat.
func set_active(value: bool) -> void:
	active = value

	if active:
		# Come back behind the car, whatever the view was left at.
		_yaw = 0.0
		_pitch = _rest_pitch
		_snap = true
		fov = _rest_fov
		make_current()
