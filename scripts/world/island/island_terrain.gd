class_name IslandTerrain
extends Node3D
## Static support stays resident even when a vehicle is left behind. Only the
## immutable height field is read by workers. Scene changes happen on the main thread.

const NEAR_SHARE := 0.62

var heightfield: IslandHeightfield
var chunk_size := 500.0
var lod_distance := 2600.0
var far_cell_size := 50.0
var _tiles: Array[Tile] = []
var _pending: Array[Tile] = []
var _details: Array[Detail] = []
var _changes: Array[Detail] = []
var _in_flight := 0
var _last := Vector2.INF
var _elapsed := 0.0
var _next_detail := 0
var _ahead := Vector2.ZERO
var _focus := Vector2.ZERO
var _far_step: int
var _cells: int

## Frames one round over all details takes.
const DETAIL_SLICES := 16.0

class Tile:
	var start: Vector2i
	var end: Vector2i
	var center: Vector2
	var view := MeshInstance3D.new()
	var horizon: ArrayMesh
	var step: int
	var wanted: int
	var job := -1
	var result: Array
	var faces: PackedVector3Array
	var priority: float


func build(field: IslandHeightfield, preview: bool = false) -> void:
	heightfield = field
	_cells = maxi(4, roundi(chunk_size / field.cell_size))
	_far_step = maxi(2, roundi(far_cell_size / field.cell_size))
	var material := IslandMaterials.load_or(IslandMaterials.TERRAIN, null)
	var yard := field.find_site("Route 9 Auto Wreckers")
	if not yard.is_empty():
		_focus = Vector2(yard.x, yard.z)
	for j in range(0, field.rows, _cells):
		for i in range(0, field.cols, _cells):
			var tile := Tile.new()
			tile.start = Vector2i(i, j)
			tile.end = Vector2i(mini(i + _cells, field.cols), mini(j + _cells, field.rows))
			tile.center = (Vector2(tile.start + tile.end) * Vector2(field.cell_x, field.cell_z)
				- Vector2(field.width, field.depth)) * 0.5
			tile.view.position = Vector3(tile.center.x, 0, tile.center.y)
			tile.view.name = "Chunk_%d_%d" % [i, j]
			tile.view.material_override = material
			tile.view.layers = 1 | IslandDetails.DECAL_LAYER
			add_child(tile.view)
			tile.step = 1 if preview else _far_step
			tile.wanted = tile.step
			_tiles.append(tile)

	# Prepare immutable samples in parallel, then publish physics and rendering
	# resources on the main thread before releasing the player.
	var group := WorkerThreadPool.add_group_task(_prepare, _tiles.size(), 6)
	WorkerThreadPool.wait_for_group_task_completion(group)
	for tile in _tiles:
		_support(tile)
		_commit(tile)
		if not preview:
			tile.horizon = tile.view.mesh
			if tile.center.distance_to(_focus) < chunk_size * 1.6:
				tile.wanted = 1
				_sample(tile, 1)
				_commit(tile)
	set_process(not preview)


func _prepare(index: int) -> void:
	var tile := _tiles[index]
	_sample(tile, tile.step)
	var field := heightfield
	var faces := PackedVector3Array()
	var stride := field.cols + 1
	for j in range(tile.start.y, tile.end.y):
		var z := j * field.cell_z - field.depth * 0.5 - tile.center.y
		for i in range(tile.start.x, tile.end.x):
			var x := i * field.cell_x - field.width * 0.5 - tile.center.x
			var k := j * stride + i
			var b := Vector3(x + field.cell_x, field.heights[k + 1], z)
			var c := Vector3(x, field.heights[k + stride], z + field.cell_z)
			faces.append(Vector3(x, field.heights[k], z))
			faces.append(b)
			faces.append(c)
			faces.append(b)
			faces.append(Vector3(x + field.cell_x, field.heights[k + stride + 1], z + field.cell_z))
			faces.append(c)
	tile.faces = faces


func _support(tile: Tile) -> void:
	var body := StaticBody3D.new()
	body.set_meta(TireSurface.SURFACE_KEY, TireSurface.Kind.DIRT)
	body.position = tile.view.position
	var shape := CollisionShape3D.new()
	var ground := ConcavePolygonShape3D.new()
	ground.set_faces(tile.faces)
	tile.faces = PackedVector3Array()
	shape.shape = ground
	body.add_child(shape)
	add_child(body)


# Keep every edge sample at every level. Fan only the boundary quads so
# neighbours can switch independently without skirts or vertical cracks.
func _sample(tile: Tile, step: int) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var morph := PackedVector2Array()
	var switch_at := lod_distance * (NEAR_SHARE if step == 1 else 1.0)
	var lookup := {}
	var field := heightfield
	for j in range(tile.start.y, tile.end.y, step):
		for i in range(tile.start.x, tile.end.x, step):
			var right := mini(i + step, tile.end.x)
			var bottom := mini(j + step, tile.end.y)
			var ring: Array[Vector2i] = []
			for x in range(i, right, 1 if j == tile.start.y else step):
				ring.append(Vector2i(x, j))
			for z in range(j, bottom, 1 if right == tile.end.x else step):
				ring.append(Vector2i(right, z))
			for x in range(right, i, -1 if bottom == tile.end.y else -step):
				ring.append(Vector2i(x, bottom))
			for z in range(bottom, j, -1 if i == tile.start.x else -step):
				ring.append(Vector2i(i, z))
			if ring.size() > 4:
				ring.append(Vector2i((i + right) >> 1, (j + bottom) >> 1))
			for point in ring:
				if lookup.has(point):
					continue
				lookup[point] = vertices.size()
				var x := point.x * field.cell_x - field.width * 0.5
				var z := point.y * field.cell_z - field.depth * 0.5
				var y := field.heights[point.y * (field.cols + 1) + point.x]
				var n := field.get_normal(x, z)
				vertices.append(Vector3(x - tile.center.x, y, z - tile.center.y))
				normals.append(n)
				if step < _far_step:
					morph.append(Vector2(_parent_delta(tile, point, step, y), switch_at))
				colors.append(field.get_vertex_color(x, z, y, n))
			if ring.size() == 4:
				for k in [0, 1, 3, 1, 2, 3]:
					indices.append(lookup[ring[k]])
			else:
				for k in ring.size() - 1:
					indices.append(lookup[ring[k]])
					indices.append(lookup[ring[(k + 1) % (ring.size() - 1)]])
					indices.append(lookup[ring[-1]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if not morph.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = morph
	tile.result = arrays


# Interior samples removed by doubling the stride sit midway along a parent
# edge or diagonal. Move them onto it before the mesh changes. Shared borders
# never move, and the centre of each parent boundary fan is retained.
func _parent_delta(tile: Tile, point: Vector2i, step: int, y: float) -> float:
	if point.x in [tile.start.x, tile.end.x] or point.y in [tile.start.y, tile.end.y]:
		return 0.0
	var span := 2 * step
	var local := (point - tile.start) % span
	var offset := Vector2i(local.x, -local.y)
	if local.x == step and local.y == step:
		var low := point - local
		var high := low + Vector2i.ONE * span
		if low.x == tile.start.x or low.y == tile.start.y or high.x == tile.end.x or high.y == tile.end.y:
			return 0.0
	elif local.x % step or local.y % step:
		# A child fan centre lies halfway from a corner to the parent centre.
		offset = Vector2i.ONE * step - local
	var a := point - offset
	var b := point + offset
	if a.clamp(tile.start, tile.end) != a or b.clamp(tile.start, tile.end) != b:
		return 0.0
	var stride := heightfield.cols + 1
	return (heightfield.heights[a.y * stride + a.x] + heightfield.heights[b.y * stride + b.x]) * 0.5 - y


func _commit(tile: Tile) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tile.result)
	tile.result = []
	tile.view.mesh = mesh
	tile.step = tile.wanted


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if camera.far < 10500.0:
		camera.far = 10500.0
	for i in mini(32, _changes.size()):
		var detail: Detail = _changes.pop_back()
		detail.queued = false
		detail.swap(not detail.loaded)
		if detail.building:
			break
	for tile in _tiles:
		if tile.job >= 0 and WorkerThreadPool.is_task_completed(tile.job):
			WorkerThreadPool.wait_for_task_completion(tile.job)
			tile.job = -1
			_commit(tile)
			_in_flight -= 1
			break
	_check_details(Vector2(camera.global_position.x, camera.global_position.z))
	_elapsed += delta
	if _elapsed > 0.15:
		var here := Vector2(camera.global_position.x, camera.global_position.z)
		var ahead := Vector2.ZERO if not _last.is_finite() else ((here - _last) / _elapsed * 2.0).limit_length(chunk_size)
		_ahead = ahead
		_last = here
		_elapsed = 0.0
		_pending.clear()
		for tile in _tiles:
			if tile.job >= 0:
				continue
			var distance := minf(here.distance_to(tile.center), (here + ahead).distance_to(tile.center))
			var margin := chunk_size * 0.35
			var near := lod_distance * NEAR_SHARE + (margin if tile.step == 1 else 0.0)
			var medium := lod_distance + (margin if tile.step < _far_step else 0.0)
			tile.wanted = 1 if distance < near else (2 if distance < medium else _far_step)
			if tile.wanted == _far_step and tile.step != _far_step:
				tile.view.mesh = tile.horizon
				tile.step = _far_step
			elif tile.wanted != tile.step:
				tile.priority = distance
				_pending.append(tile)
		_pending.sort_custom(func(a: Tile, b: Tile) -> bool: return a.priority > b.priority)
	if _in_flight < 2 and not _pending.is_empty():
		var tile: Tile = _pending.pop_back()
		tile.job = WorkerThreadPool.add_task(_sample.bind(tile, tile.wanted))
		_in_flight += 1


func _exit_tree() -> void:
	for tile in _tiles:
		if tile.job >= 0:
			WorkerThreadPool.wait_for_task_completion(tile.job)
			tile.job = -1


# Keep placements as CPU data. The GPU batches and full landmark meshes can
# be discarded independently of the gameplay nodes and their collision.
class Detail:
	var center: Vector2
	var reach: float
	var batch: MultiMeshInstance3D
	var buffer: PackedFloat32Array
	var count: int
	var building: MeshInstance3D
	var arrays: Array
	var silhouette: ArrayMesh
	var loaded := true
	var queued := false

	func swap(nearby: bool) -> void:
		loaded = nearby
		if batch != null:
			batch.multimesh.instance_count = count if nearby else 0
			if nearby:
				batch.multimesh.buffer = buffer
		elif nearby:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			building.mesh = mesh
		else:
			building.mesh = silhouette


func register_details(world: Node3D) -> void:
	for layer in ["Scatter", "Highway", "RoadDetails"]:
		var parent := world.get_node_or_null(NodePath(layer))
		if parent == null:
			continue
		for node: MultiMeshInstance3D in parent.find_children("*", "MultiMeshInstance3D", true, false):
			var detail := Detail.new()
			detail.batch = node
			detail.buffer = node.multimesh.buffer
			if detail.buffer.is_empty():
				continue
			detail.count = node.multimesh.instance_count
			detail.center = Vector2(node.global_position.x, node.global_position.z)
			detail.reach = node.visibility_range_end + chunk_size
			_details.append(detail)

	for node: MeshInstance3D in world.get_node("PointsOfInterest").find_children("Mesh", "MeshInstance3D", true, false):
		if not node.get_parent().has_meta(&"poi_kind"):
			continue
		var detail := Detail.new()
		detail.building = node
		detail.center = Vector2(node.global_position.x, node.global_position.z)
		detail.reach = 900
		detail.arrays = node.mesh.surface_get_arrays(0)
		detail.silhouette = _silhouette(detail.arrays)
		_details.append(detail)


# Site meshes are unindexed flat-shaded triangles. Retain the large faces
# and long truss members, dropping small fittings at skyline distances.
func _silhouette(arrays: Array) -> ArrayMesh:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for i in range(0, vertices.size(), 3):
		var a := vertices[i+1] - vertices[i]
		var b := vertices[i+2] - vertices[i]
		if a.cross(b).length_squared() < 0.45 and maxf(a.length_squared(), b.length_squared()) < 12:
			continue
		for k in range(i, i + 3):
			v.append(vertices[k])
			n.append(normals[k])
			c.append(colors[k])
	var reduced := []
	reduced.resize(Mesh.ARRAY_MAX)
	reduced[Mesh.ARRAY_VERTEX] = v
	reduced[Mesh.ARRAY_NORMAL] = n
	reduced[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	if not v.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, reduced)
	return mesh


# Walks a slice of the details every frame instead of all of them at once, so
# thousands of plant cells never add up to a hitch.
func _check_details(here: Vector2) -> void:
	var predicted := here + _ahead
	for i in ceili(_details.size() / DETAIL_SLICES):
		_next_detail = (_next_detail + 1) % _details.size()
		var detail := _details[_next_detail]
		if detail.queued:
			continue
		var distance := minf(here.distance_to(detail.center), predicted.distance_to(detail.center))
		if detail.loaded and distance > detail.reach + chunk_size * 0.5:
			detail.queued = true
			_changes.push_front(detail)
		elif not detail.loaded and distance < detail.reach:
			detail.queued = true
			_changes.append(detail)
