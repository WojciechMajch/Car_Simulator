class_name SitePlacement
extends RefCounted

const MAX_SLOPE := 15.0
const SUPPORT_ERROR := 0.16


# Decorative MultiMesh rocks and trees have no physics. Index their footprints
# separately so the placement test never changes vehicle collision.
var scenery := {}
const CELL := 20.0


func index_scenery(world: Node) -> void:
	var scatter := world.find_child("Scatter", true, false)
	if not scatter:
		return
	for name in ["DeadTrees", "JoshuaTrees", "Acacias", "Rocks", "RocksB", "Stumps"]:
		var layer := scatter.get_node_or_null(NodePath(name))
		if not layer:
			continue
		for cell: MultiMeshInstance3D in layer.get_children():
			for i in cell.multimesh.instance_count:
				var pose := cell.global_transform * cell.multimesh.get_instance_transform(i)
				var scale := pose.basis.get_scale().length() / sqrt(3.0)
				var p := pose.origin
				var key := Vector2i((Vector2(p.x, p.z) / CELL).floor())
				if not scenery.has(key):
					scenery[key] = []
				scenery[key].append(Vector4(p.x, p.y, p.z, scale * 0.65))


func scenery_clear(pose: Transform3D, size: Vector3) -> bool:
	var key := Vector2i((Vector2(pose.origin.x, pose.origin.z) / CELL).floor())
	var inverse := pose.affine_inverse()
	for x in range(-1, 2):
		for z in range(-1, 2):
			for obstacle: Vector4 in scenery.get(key + Vector2i(x, z), []):
				var point := inverse * Vector3(obstacle.x, obstacle.y, obstacle.z)
				if absf(point.y) < 3 and absf(point.x) < size.x / 2 + obstacle.w and absf(point.z) < size.z / 2 + obstacle.w:
					return false
	return true


func terrain(site: ConstructionSite, at: Vector3, yaw: float) -> bool:
	var space := site.get_world_3d().direct_space_state
	var size: Vector3 = ConstructionSite.SIZE[site.kind]
	# Estimate the support plane across the entire footprint before testing relief.
	var flat := Basis(Vector3.UP, yaw)
	var supports: Array[Vector3] = []
	for axis in [flat.x * size.x * 0.49, flat.z * size.z * 0.49]:
		for side in [-1, 1]:
			var p: Vector3 = at + axis * side
			var hit := _ground(space, p, 4)
			if hit.is_empty():
				return false
			supports.append(hit.position)
	var normal := (supports[3] - supports[2]).cross(supports[1] - supports[0]).normalized()
	if normal.y < cos(deg_to_rad(MAX_SLOPE)):
		return false
	at.y = (supports[0].y + supports[1].y + supports[2].y + supports[3].y) * 0.25
	var basis := Basis(Quaternion(Vector3.UP, normal)) * flat
	site.global_transform = Transform3D(basis, at)
	for yard in site.get_tree().get_nodes_in_group(Junkyard.GROUP):
		var local: Vector3 = yard.to_local(at)
		var radius := Vector2(size.x, size.z).length() / 2
		if absf(local.x) < JunkyardDecor.OUTER_X + radius and absf(local.z) < JunkyardDecor.OUTER_Z + radius:
			return false
	var steps_x := maxi(2, ceili(size.x))
	var steps_z := maxi(2, ceili(size.z))
	for x in steps_x + 1:
		for z in steps_z + 1:
			var p := site.to_global(Vector3(size.x * (float(x) / steps_x - 0.5), 0, size.z * (float(z) / steps_z - 0.5)))
			var hit := _ground(space, p, SUPPORT_ERROR)
			if hit.is_empty() or hit.normal.y < cos(deg_to_rad(MAX_SLOPE)):
				return false
	return scenery_clear(site.global_transform, size) and site.clear()


static func _ground(space: PhysicsDirectSpaceState3D, p: Vector3, height: float) -> Dictionary:
	var offset := Vector3.UP * height
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + offset, p - offset, 1))
	if hit.is_empty() or not hit.collider.has_meta(TireSurface.SURFACE_KEY):
		return {}
	return hit


static func snap(site: ConstructionSite, at: Vector3, yaw: float) -> Vector3:
	var best := 1.65
	var result := at
	var direction := Basis(Vector3.UP, yaw).x
	for other: ConstructionSite in site.get_tree().get_nodes_in_group(&"construction_sites"):
		if not other.is_panel() or other.is_queued_for_deletion() or at.distance_squared_to(other.global_position) > 30:
			continue
		var along := other.global_basis.x
		var angle := absf(along.normalized().dot(direction))
		if angle > 0.08 and angle < 0.96:
			continue
		for side in [-1, 1]:
			var end := other.to_global(Vector3(side * (1.4 if angle < 0.08 else 1.5), 0, 0))
			for sign_x in [-1, 1]:
				if angle > 0.96 and along.dot(direction) * sign_x * side < 0:
					continue
				var candidate: Vector3 = end + direction * (1.6 if angle < 0.08 else 1.5) * sign_x
				var distance := at.distance_to(candidate)
				if distance < best:
					best = distance
					result = candidate
	return result
