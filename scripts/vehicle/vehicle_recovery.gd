class_name VehicleRecovery
extends RefCounted
## Local recovery follows a checked lift, turn and lower path around the COM.

const DURATION: float = 0.9
const PATH_STEPS: int = 48
const SAFE_SLOPE: float = 0.68
const CLEARANCE: float = 0.09

var active: bool = false
var _start: Transform3D
var _target: Transform3D
var _elapsed: float = 0.0
var _lift_height: float = 0.0
var _query := PhysicsShapeQueryParameters3D.new()
var _shape_offset: Transform3D
var _previous_freeze_mode: int


func begin(car: RigidBody3D, axle_points: PackedVector3Array) -> bool:
	var hull := car.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if hull == null or hull.shape == null or car.freeze:
		return false

	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var center: Vector3 = car.to_global(car.center_of_mass)
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, car.collision_mask, [car.get_rid()])
	var ground: Dictionary = _ground_at(space, ray, center)
	if ground.is_empty():
		return false
	var up: Vector3 = ground.normal
	if up.y < SAFE_SLOPE or car.global_basis.y.dot(up) > 0.50:
		return false

	var forward: Vector3 = -car.global_basis.z.slide(up)
	if forward.length_squared() < 0.05:
		forward = up.cross(car.global_basis.x)
	forward = forward.normalized()
	var basis := Basis(forward.cross(up), up, -forward)
	# Keep the world-space horizontal center of mass at the resting location.
	var shifted_origin: Vector3 = center - basis * car.center_of_mass
	var ground_offset: float = -INF
	var lowest_offset: float = INF
	for wheel: Vector3 in axle_points:
		var wheel_point: Vector3 = shifted_origin + basis * wheel
		var support: Dictionary = _ground_at(space, ray, wheel_point)
		if support.is_empty() or support.normal.y < SAFE_SLOPE:
			return false
		var offset: float = support.position.y - wheel_point.y
		ground_offset = maxf(ground_offset, offset)
		lowest_offset = minf(lowest_offset, offset)
	if ground_offset - lowest_offset > 0.50:
		return false

	_target = Transform3D(basis, shifted_origin + Vector3.UP * (ground_offset + CLEARANCE))
	_start = car.global_transform
	_shape_offset = hull.transform
	_query.shape = hull.shape
	_query.collision_mask = car.collision_mask
	_query.exclude = [car.get_rid()]
	var target_center: Vector3 = _target * car.center_of_mass
	_lift_height = maxf(center.y, target_center.y) + 1.15
	# Validate the swept poses before moving. A second check during the turn
	# lets a walking player or another body cross the path safely.
	for step in range(1, PATH_STEPS + 1):
		if not _clear(space, _pose(float(step) / PATH_STEPS, car.center_of_mass)):
			return false

	# Start at the first checked lift pose so tiny settling penetrations
	# cannot stall the animation at its original ground contact.
	_elapsed = DURATION / PATH_STEPS
	_previous_freeze_mode = car.freeze_mode
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	car.freeze = true
	car.global_transform = _pose(_elapsed / DURATION, car.center_of_mass)
	active = true
	return true


func advance(car: RigidBody3D, delta: float) -> void:
	var next: float = minf(_elapsed + delta, DURATION)
	var pose: Transform3D = _pose(next / DURATION, car.center_of_mass)
	if not _clear(car.get_world_3d().direct_space_state, pose):
		return

	_elapsed = next
	car.global_transform = pose
	if _elapsed >= DURATION:
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.freeze = false
		car.freeze_mode = _previous_freeze_mode
		car.sleeping = false
		active = false


func cancel(car: RigidBody3D) -> void:
	if active:
		car.freeze = false
		car.freeze_mode = _previous_freeze_mode
		active = false


func _pose(progress: float, com: Vector3) -> Transform3D:
	var start_center: Vector3 = _start * com
	var end_center: Vector3 = _target * com
	var turning: float = smoothstep(0.24, 0.75, progress)
	var basis: Basis = _start.basis.slerp(_target.basis, turning).orthonormalized()
	var rising: float = smoothstep(0.0, 0.24, progress)
	var lowering: float = smoothstep(0.75, 1.0, progress)
	var center: Vector3 = start_center.lerp(end_center, turning)
	center.y = lerpf(lerpf(start_center.y, _lift_height, rising), end_center.y, lowering)
	return Transform3D(basis, center - basis * com)


func _clear(space: PhysicsDirectSpaceState3D, pose: Transform3D) -> bool:
	_query.transform = pose * _shape_offset
	return space.intersect_shape(_query, 1).is_empty()


func _ground_at(
	space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, point: Vector3
) -> Dictionary:
	ray.from = point + Vector3.UP * 1.8
	ray.to = point - Vector3.UP * 3.2
	var hit: Dictionary = space.intersect_ray(ray)
	if not hit.is_empty() and hit.collider is StaticBody3D:
		return hit
	return {}
