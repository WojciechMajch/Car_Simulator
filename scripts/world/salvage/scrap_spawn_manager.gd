class_name ScrapSpawnManager
extends Node3D
## Bounded physics checks and separate queues for first fill and replacements.

const PICKUP_SCENE: PackedScene = preload("res://scenes/salvage/metal_scrap_pickup.tscn")
const WORLD_MASK: int = 1
const BATCH_SIZE: int = 3
const ATTEMPTS_PER_PICKUP: int = 12

@export_range(0, 1000, 1) var target_count: int = 180
@export_range(0.1, 600.0, 0.1) var minimum_respawn_delay: float = 18.0
@export_range(0.1, 600.0, 0.1) var maximum_respawn_delay: float = 55.0
@export_range(0.0, 5000.0, 1.0, "or_greater") var minimum_player_respawn_distance: float = 200.0
@export_range(1.0, 200.0, 0.5) var minimum_scrap_spacing: float = 22.0
@export var model_variations: PackedInt32Array = PackedInt32Array([0, 1, 2, 3, 4, 5])

var heightfield: IslandHeightfield
var _rng := RandomNumberGenerator.new()
var _active: Dictionary[int, MetalScrapPickup] = {}
var _pending: Array[Vector4] = []
var _initial_remaining: int
var _elapsed: float
var _next_update: float
var _poi: Array[Vector2] = []
var _road_points: Array[Vector3] = []
var _obstruction := BoxShape3D.new()


func start(field: IslandHeightfield) -> void:
	heightfield = field
	_rng.randomize()
	_initial_remaining = target_count
	_obstruction.size = Vector3(1.2, 0.48, 1.2)
	for road: Dictionary in heightfield.roads:
		var points: PackedVector3Array = road["points"]
		for i: int in range(1, points.size(), 8):
			_road_points.append(points[i])
	for camp: Dictionary in heightfield.camps:
		_poi.append(Vector2(float(camp["x"]), float(camp["z"])))
	for group: StringName in [AbandonedWreck.GROUP, &"salvage_landmarks"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var point: Vector3 = to_local((node as Node3D).global_position)
			_poi.append(Vector2(point.x, point.z))
	set_physics_process(target_count > 0)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if heightfield == null or _elapsed < _next_update:
		return
	_next_update = _elapsed + (0.10 if _initial_remaining > 0 else 0.75)
	var observers: Array[VehicleInteraction] = []
	for node: Node in get_tree().get_nodes_in_group(VehicleInteraction.GROUP):
		var interaction := node as VehicleInteraction
		if interaction != null and is_instance_valid(interaction.player):
			observers.append(interaction)
	var attempts: int = 0
	# Prioritize replacements that have already reached their delay.
	for i: int in range(_pending.size() - 1, -1, -1):
		if attempts >= BATCH_SIZE:
			break
		var request: Vector4 = _pending[i]
		if request.w > _elapsed:
			continue
		attempts += 1
		if _spawn(observers, Vector3(request.x, request.y, request.z)):
			_pending.remove_at(i)
		else:
			request.w = _elapsed + 5.0
			_pending[i] = request
	while _initial_remaining > 0 and attempts < BATCH_SIZE:
		attempts += 1
		if not _spawn(observers):
			break
		_initial_remaining -= 1


func _spawn(observers: Array[VehicleInteraction], previous: Vector3 = Vector3.INF) -> bool:
	var replacement: bool = previous.is_finite()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best: Dictionary = {}
	for attempt: int in ATTEMPTS_PER_PICKUP:
		var local_spot: Vector2 = _sample_map()
		var candidate: Dictionary = _probe(space, local_spot)
		if candidate.is_empty():
			continue
		var point: Vector3 = candidate.position
		if replacement and (
			point.distance_squared_to(previous) < minimum_scrap_spacing * minimum_scrap_spacing
			or not _far_from_players(point, observers)
		):
			continue
		best = candidate
		if not replacement or _out_of_sight(space, point, observers):
			break
	if best.is_empty():
		return false
	var up: Vector3 = best.normal
	var location: Vector3 = best.position + up * 0.012
	if replacement and not _far_from_players(location, observers):
		return false

	var pickup := PICKUP_SCENE.instantiate() as MetalScrapPickup
	if not model_variations.is_empty():
		pickup.model_variant = clampi(model_variations[_rng.randi_range(0, model_variations.size() - 1)], 0, 5)
	var heading: Vector3 = (Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Vector3.BACK).slide(up).normalized()
	var pose := Transform3D(Basis(up.cross(heading), up, heading), location)
	pickup.transform = global_transform.affine_inverse() * pose
	var id: int = pickup.get_instance_id()
	_active[id] = pickup
	pickup.tree_exited.connect(_removed.bind(id, location), CONNECT_ONE_SHOT)
	add_child(pickup)
	return true


func _removed(id: int, previous: Vector3) -> void:
	if not _active.erase(id):
		return
	var delay: float = _rng.randf_range(minimum_respawn_delay, maxf(minimum_respawn_delay, maximum_respawn_delay))
	_pending.append(Vector4(previous.x, previous.y, previous.z, _elapsed + delay))


func _sample_map() -> Vector2:
	var choice: float = _rng.randf()
	if choice < 0.37 and not _road_points.is_empty():
		var point: Vector3 = _road_points[_rng.randi_range(0, _road_points.size() - 1)]
		return Vector2(point.x, point.z) + _scatter_offset(7.0, 25.0)
	if choice < 0.65 and not _poi.is_empty():
		return _poi[_rng.randi_range(0, _poi.size() - 1)] + _scatter_offset(5.5, 28.0)
	return Vector2(_rng.randf_range(-heightfield.width * 0.49, heightfield.width * 0.49),
		_rng.randf_range(-heightfield.depth * 0.49, heightfield.depth * 0.49))


func _scatter_offset(minimum: float, maximum: float) -> Vector2:
	return Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(minimum, maximum)


func _probe(space: PhysicsDirectSpaceState3D, at: Vector2) -> Dictionary:
	if heightfield.basin_distance(at.x, at.y) < 38.0 or heightfield.get_normal(at.x, at.y).y < 0.89:
		return {}
	var origin: Vector3 = to_global(Vector3(at.x, heightfield.get_surface_height(at.x, at.y), at.y))
	var ground_ray := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 4.0,
		origin - Vector3.UP * 1.5, WORLD_MASK)
	var hit: Dictionary = space.intersect_ray(ground_ray)
	if hit.is_empty() or not (hit.collider is StaticBody3D) or not hit.collider.has_meta(TireSurface.SURFACE_KEY):
		return {}
	var up: Vector3 = hit.normal
	if up.y < 0.88:
		return {}
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = _obstruction
	clearance.collision_mask = WORLD_MASK | MetalScrapPickup.QUERY_LAYER
	clearance.collide_with_areas = true
	clearance.exclude = [hit.rid]
	var point: Vector3 = hit.position
	var spawn_point: Vector3 = point + up * 0.012
	var spacing_squared: float = minimum_scrap_spacing * minimum_scrap_spacing
	for pickup: MetalScrapPickup in _active.values():
		if pickup.global_position.distance_squared_to(spawn_point) < spacing_squared:
			return {}
	var side: Vector3 = Vector3.RIGHT.slide(up).normalized()
	clearance.transform = Transform3D(Basis(side, up, side.cross(up)), point + up * 0.25)
	if not space.intersect_shape(clearance, 1).is_empty():
		return {}
	return hit


func _far_from_players(point: Vector3, observers: Array[VehicleInteraction]) -> bool:
	var minimum_squared: float = minimum_player_respawn_distance * minimum_player_respawn_distance
	for observer: VehicleInteraction in observers:
		var seat: DriverSeat = observer.get_occupied_seat()
		var position: Vector3 = seat.global_position if is_instance_valid(seat) else observer.player.global_position
		if position.distance_squared_to(point) < minimum_squared:
			return false
		var vehicle: Node3D = observer.get_occupied_vehicle()
		if is_instance_valid(vehicle) and vehicle.global_position.distance_squared_to(point) < minimum_squared:
			return false
	return true


func _out_of_sight(space: PhysicsDirectSpaceState3D, point: Vector3, observers: Array[VehicleInteraction]) -> bool:
	for observer: VehicleInteraction in observers:
		var seat: DriverSeat = observer.get_occupied_seat()
		var camera: Camera3D = seat.get_driving_camera() if is_instance_valid(seat) else observer.walking_camera
		if camera == null or not camera.is_position_in_frustum(point):
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point + Vector3.UP * 0.25, WORLD_MASK)
		var excluded: Array[RID] = [observer.player.get_rid()]
		var vehicle := observer.get_occupied_vehicle() as CollisionObject3D
		if vehicle != null:
			excluded.append(vehicle.get_rid())
		ray.exclude = excluded
		if space.intersect_ray(ray).is_empty():
			return false
	return true
