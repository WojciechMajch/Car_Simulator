class_name IslandRoads
extends Node3D
## Draws every road in the height field: the paved highway, the gravel service
## roads, the dirt tracks with their wheel ruts and the narrow off-road trails.
##
## The benches are already cut into the terrain by `IslandHeightfield`; this only
## lays the driving surface on top, so a wheel never meets a step at the edge.

var heightfield: IslandHeightfield
## How far each surface sits above the ground under it, in metres. Every surface
## has its own step, so where two roads cross exactly one of them is on top
## instead of both being drawn into the same depth.
var paved_lift: float = 0.03
var gravel_lift: float = 0.04
var dirt_lift: float = 0.05
var rut_lift: float = 0.065
## Spacing of the ribbon vertices along and across the road, in metres.
var ribbon_step: float = 2.5

var _asphalt: Material
var _gravel: Material
var _dirt: Material
var _rut: Material
var _shoulder: Material
const PAVED_CELL := 40.0

var _paved_grid: Dictionary = {}
var _paved: Array[Dictionary] = []
## The asphalt as laid: the highway, and each paved spur up to the highway's edge.
var paved_runs: Array[Dictionary] = []
## Rows of a ribbon per mesh, so each piece can be culled on its own.
const STRIP_ROWS := 160
var _strips: Array[Dictionary] = []
var _stack: float = 0.0
## Width of the gravel strip beside paved and gravel roads, in metres.
var shoulder_width: float = 1.8
## Kept below the road's own lift, so the road edge draws on top of it.
var shoulder_lift: float = 0.02

@export_group("Look")
var asphalt_color: Color = Color(0.17, 0.17, 0.18)
var gravel_color: Color = Color(0.46, 0.4, 0.32)
var dirt_color: Color = Color(0.45, 0.35, 0.26)
var rut_color: Color = Color(0.32, 0.24, 0.17)


func build(field: IslandHeightfield) -> void:
	if field == null:
		push_error("IslandRoads: no height field.")
		return

	heightfield = field
	_make_materials()

	_paved.clear()
	_paved_grid.clear()
	paved_runs.clear()
	_strips.clear()
	# The highway comes first, and its asphalt runs through every junction. A road
	# that meets asphalt already laid stops at its edge instead of being painted
	# over it: the paved spurs at the highway, the lesser roads at all of them.
	for index in field.roads.size():
		var road: Dictionary = field.roads[index]
		var paved := int(road["surface"]) == IslandHeightfield.Surface.PAVED
		# Where two roads of one kind overlap, neither may share the other's depth.
		_stack = 0.002 * float(index % 5)
		for run in _outside_paved(road["points"]):
			var piece := road.duplicate()
			piece["points"] = run
			_build_road(piece)
			if paved:
				paved_runs.append(piece)
		if paved:
			_paved.append(road)
			_index_paved(road)
	_lay_strips()


## Splits a road's centreline into the runs that lie outside every paved road,
## each ended exactly at the asphalt's edge.
func _outside_paved(points: PackedVector3Array) -> Array[PackedVector3Array]:
	var runs: Array[PackedVector3Array] = []
	var current := PackedVector3Array()
	for index in points.size():
		var point := points[index]
		var outside := _paved_clearance(point) > 0.0
		if index > 0:
			var previous := points[index - 1]
			var was_outside := _paved_clearance(previous) > 0.0
			if outside != was_outside:
				var edge := _edge_between(previous, point, was_outside)
				if was_outside:
					current.append(edge)
					if current.size() >= 2:
						runs.append(current)
					current = PackedVector3Array()
				else:
					current.append(edge)
		if outside:
			current.append(point)
	if current.size() >= 2:
		runs.append(current)

	return runs


## Paved segments by PAVED_CELL grid cell: [a, b, half width] for every cell
## the segment's widened bounds touch.
func _index_paved(road: Dictionary) -> void:
	var line: PackedVector3Array = road["points"]
	var half := float(road["width"]) * 0.5 + 0.4
	for index in range(line.size() - 1):
		var a := Vector2(line[index].x, line[index].z)
		var b := Vector2(line[index + 1].x, line[index + 1].z)
		var low := (a.min(b) - Vector2.ONE * half) / PAVED_CELL
		var high := (a.max(b) + Vector2.ONE * half) / PAVED_CELL
		for cx in range(floori(low.x), floori(high.x) + 1):
			for cz in range(floori(low.y), floori(high.y) + 1):
				var key := Vector2i(cx, cz)
				if not _paved_grid.has(key):
					_paved_grid[key] = []
				(_paved_grid[key] as Array).append([a, b, half])


## Distance from a point to the edge of the nearest paved road plus a small
## margin, negative inside it. Only the sign is used, so roads farther than one
## grid cell away count as INF.
func _paved_clearance(point: Vector3) -> float:
	var best := INF
	var p := Vector2(point.x, point.z)
	var key := Vector2i(floori(p.x / PAVED_CELL), floori(p.y / PAVED_CELL))
	if not _paved_grid.has(key):
		return best
	for segment: Array in _paved_grid[key]:
		var a: Vector2 = segment[0]
		var ab: Vector2 = segment[1] - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t) - float(segment[2]))
	return best


## The point between `a` and `b` where the line meets the asphalt's edge.
func _edge_between(a: Vector3, b: Vector3, a_outside: bool) -> Vector3:
	var low := 0.0
	var high := 1.0
	for step in 20:
		var mid := (low + high) * 0.5
		var outside := _paved_clearance(a.lerp(b, mid)) > 0.0
		if outside == a_outside:
			low = mid
		else:
			high = mid
	return a.lerp(b, (low + high) * 0.5)


func _make_materials() -> void:
	# The stylized road shaders, with the old flat colours as the fallback.
	_asphalt = IslandMaterials.load_or(IslandMaterials.ROAD_ASPHALT, _make_material(asphalt_color))
	_gravel = IslandMaterials.load_or(IslandMaterials.ROAD_GRAVEL, _make_material(gravel_color))
	_dirt = IslandMaterials.load_or(IslandMaterials.ROAD_DIRT, _make_material(dirt_color))
	_rut = IslandMaterials.load_or(IslandMaterials.ROAD_RUT, _make_material(rut_color))
	_shoulder = IslandMaterials.load_or(IslandMaterials.ROAD_SHOULDER, _make_material(gravel_color))


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.98
	material.metallic_specular = 0.1
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	return material


func _build_road(road: Dictionary) -> void:
	var points: PackedVector3Array = road["points"]
	var width: float = road["width"]
	var surface: int = road["surface"]

	match surface:
		IslandHeightfield.Surface.PAVED:
			_add_ribbon(points, width, paved_lift, 0.0, _asphalt)
			_add_shoulders(points, width)
		IslandHeightfield.Surface.GRAVEL:
			_add_ribbon(points, width, gravel_lift, 0.0, _gravel)
			_add_shoulders(points, width)
		_:
			_add_ribbon(points, width, dirt_lift, 0.0, _dirt)
			var ruts := width * 0.3
			_add_ribbon(points, 0.5, rut_lift, -ruts, _rut)
			_add_ribbon(points, 0.5, rut_lift, ruts, _rut)


## A strip of loose gravel along both edges, tucked a little under the road
## edge and fading into the ground on its outer side.
func _add_shoulders(points: PackedVector3Array, width: float) -> void:
	var offset := width * 0.5 + shoulder_width * 0.5 - 0.25
	for side: float in [-1.0, 1.0]:
		_add_ribbon(points, shoulder_width, shoulder_lift, offset * side, _shoulder)


## Lays a strip along the road centreline. `offset` moves it sideways, used for
## the two wheel ruts of a dirt track.
##
## The strip is resampled every `ribbon_step` metres along the road and split
## into columns about as wide, and every vertex sits `lift` above the highest
## terrain within half a step of it. The terrain is piecewise flat on a 12.5 m
## grid, so a coarse strip laid over it dipped under the ground between its
## vertices; this dense one follows the ground the wheels actually roll on and
## stays a few centimetres above it.
##
## Each vertex carries a UV (`x` across the strip from 0 to 1, `y` in metres
## along it) and the terrain colour under it, which the road shader uses to vary
## the surface and to fade the edges into the ground. Drawing only: the strips
## have no collision, the carved terrain carries the wheels.
func _add_ribbon(
	points: PackedVector3Array,
	width: float,
	lift: float,
	offset: float,
	material: Material
) -> void:
	var samples := _resample(points, ribbon_step)
	var centres: PackedVector3Array = samples["centres"]
	var laterals: PackedVector3Array = samples["laterals"]
	var along: PackedFloat32Array = samples["along"]
	var count := centres.size()
	if count < 2:
		return

	var columns := maxi(1, int(ceil(width / ribbon_step)))
	for start in range(0, count - 1, STRIP_ROWS):
		var stop := mini(start + STRIP_ROWS, count - 1) + 1
		_strips.append({
			"centres": centres.slice(start, stop),
			"laterals": laterals.slice(start, stop),
			"along": along.slice(start, stop),
			"columns": columns,
			"left": offset - width * 0.5,
			"width": width,
			"lift": lift + _stack,
			"material": material,
		})


## Computes the queued strips on the worker threads, then makes their meshes and
## query shapes here, where the servers want them.
func _lay_strips() -> void:
	if _strips.is_empty():
		return
	var group := WorkerThreadPool.add_group_task(_compute_strip, _strips.size(), 5, true, "Road ribbons")
	WorkerThreadPool.wait_for_group_task_completion(group)
	for strip: Dictionary in _strips:
		_finish_strip(strip)
	_strips.clear()


## Fills in one strip's vertex arrays. Reads the height field only.
##
## A vertex sits on the terrain, raised by how much the ground bulges around it.
## The terrain is flat triangles, so between two ribbon vertices it can only rise
## above the straight edge joining them where it is convex: on a crest or over a
## crease of the grid. For each of the eight neighbours (along, across and the
## diagonals) this measures the ground at the middle of that edge against the
## edge's midpoint and lifts the vertex by the largest excess. A steady slope has
## no excess, so the ribbon does not float on hills.
func _compute_strip(index: int) -> void:
	var strip: Dictionary = _strips[index]
	var centres: PackedVector3Array = strip["centres"]
	var laterals: PackedVector3Array = strip["laterals"]
	var along: PackedFloat32Array = strip["along"]
	var columns: int = strip["columns"]
	var left: float = strip["left"]
	var width: float = strip["width"]
	var lift: float = strip["lift"]
	var count := centres.size()
	var stride := columns + 1

	# One grid of vertices, rows along the road and columns across it. The terrain
	# colour is computed once per grid vertex: up to six triangles share it.
	var grid := PackedVector3Array()
	grid.resize(count * stride)
	var ground := PackedColorArray()
	ground.resize(grid.size())
	# The surface height is worked out in place, not through the height field: a
	# call per sample makes the worker threads fight over its reference count.
	var heights := heightfield.heights
	var cols := heightfield.cols
	var rows := heightfield.rows
	var cell := Vector2(heightfield.cell_x, heightfield.cell_z)
	var origin := Vector2(heightfield.width, heightfield.depth) * 0.5
	var spots := PackedVector2Array()
	spots.resize(17)
	var level := PackedFloat32Array()
	level.resize(17)
	for row in count:
		var across := Vector2(laterals[row].x, laterals[row].z) * ribbon_step
		var ahead := Vector2(across.y, -across.x)
		spots[1] = ahead
		spots[2] = -ahead
		spots[3] = across
		spots[4] = -across
		spots[5] = ahead + across
		spots[6] = ahead - across
		spots[7] = across - ahead
		spots[8] = -ahead - across
		for k in range(1, 9):
			spots[k + 8] = spots[k] * 0.5
		for column in stride:
			var vertex := centres[row] + laterals[row] * (left + width * float(column) / float(columns))
			var at_vertex := Vector2(vertex.x, vertex.z) + origin
			for k in 17:
				var place := (at_vertex + spots[k]) / cell
				var i := clampi(int(place.x), 0, cols - 1)
				var j := clampi(int(place.y), 0, rows - 1)
				var tx := place.x - float(i)
				var tz := place.y - float(j)
				var h := j * (cols + 1) + i
				if tx + tz <= 1.0:
					level[k] = heights[h] + (heights[h + 1] - heights[h]) * tx + (heights[h + cols + 1] - heights[h]) * tz
				else:
					var corner := heights[h + cols + 2]
					level[k] = corner + (heights[h + cols + 1] - corner) * (1.0 - tx) + (heights[h + 1] - corner) * (1.0 - tz)
			var excess := 0.0
			for k in range(1, 9):
				excess = maxf(excess, level[k + 8] - (level[0] + level[k]) * 0.5)
			vertex.y = level[0] + excess * 2.0 + lift
			grid[row * stride + column] = vertex
	# The ground's colour changes slowly: read at both edges of every fourth row
	# and blended between.
	for first in range(0, count - 1, 4):
		var last := mini(first + 4, count - 1)
		var c00 := _ground_color(grid[first * stride])
		var c01 := _ground_color(grid[first * stride + columns])
		var c10 := _ground_color(grid[last * stride])
		var c11 := _ground_color(grid[last * stride + columns])
		for row in range(first, last + 1):
			var t := float(row - first) / float(last - first)
			var near := c00.lerp(c10, t)
			var far := c01.lerp(c11, t)
			for column in stride:
				ground[row * stride + column] = near.lerp(far, float(column) / float(columns))

	var total := (count - 1) * columns * 6
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	vertices.resize(total)
	normals.resize(total)
	uvs.resize(total)
	colors.resize(total)
	var at := 0
	for row in count - 1:
		for column in columns:
			var a := row * stride + column
			var c := a + stride
			var normal := (grid[c] - grid[a]).cross(grid[a + 1] - grid[a])
			normal = Vector3.UP if normal.length_squared() < 0.000001 else normal.normalized()
			if normal.y < 0.0:
				normal = -normal
			for corner: int in [a, c, a + 1, a + 1, c, c + 1]:
				vertices[at] = grid[corner]
				normals[at] = normal
				uvs[at] = Vector2(float(corner % stride) / float(columns), along[corner / stride])
				colors[at] = ground[corner]
				at += 1

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	strip["arrays"] = arrays


func _finish_strip(strip: Dictionary) -> void:
	var arrays: Array = strip["arrays"]
	var material: Material = strip["material"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.visibility_range_end = 1050.0
	instance.material_override = material
	# Road decals project onto this layer as well as the default one.
	instance.layers = 1 | IslandDetails.DECAL_LAYER
	add_child(instance)

	# Ribbons are rendered just above the physical terrain. A dedicated query
	# shape identifies the topmost visible surface for smoke color and marks.
	if material != _rut:
		var kind: TireSurface.Kind = (
			TireSurface.Kind.ASPHALT if material == _asphalt else TireSurface.Kind.DIRT
		)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(arrays[Mesh.ARRAY_VERTEX])
		TireSurface.add_proxy(instance, shape, kind)


## The road centreline resampled every `step` metres, with a unit lateral
## (pointing to the road's right) and the distance along the road at each sample.
func _resample(points: PackedVector3Array, step: float) -> Dictionary:
	var centres := PackedVector3Array()
	var laterals := PackedVector3Array()
	var along := PackedFloat32Array()
	var count := points.size()
	if count < 2:
		return {"centres": centres, "laterals": laterals, "along": along}

	var travelled := 0.0
	for index in count - 1:
		var a := points[index]
		var b := points[index + 1]
		var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var length := flat.length()
		if length < 0.001:
			continue
		var lateral_a := _lateral(points, index)
		var lateral_b := _lateral(points, index + 1)
		var pieces := maxi(1, int(ceil(length / step)))
		for piece in pieces:
			var t := float(piece) / float(pieces)
			centres.append(a.lerp(b, t))
			laterals.append(lateral_a.lerp(lateral_b, t).normalized())
			along.append(travelled + length * t)
		travelled += length

	centres.append(points[count - 1])
	laterals.append(_lateral(points, count - 1))
	along.append(travelled)

	return {"centres": centres, "laterals": laterals, "along": along}


func _lateral(points: PackedVector3Array, index: int) -> Vector3:
	var previous := points[maxi(index - 1, 0)]
	var following := points[mini(index + 1, points.size() - 1)]
	if (index == 0 or index == points.size() - 1) and points[0].is_equal_approx(points[-1]):
		previous = points[-2]
		following = points[1]
	var direction := following - previous
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		direction = Vector3.FORWARD
	direction = direction.normalized()

	return Vector3(-direction.z, 0.0, direction.x)


## The terrain colour under a point, which the road edge fades into.
func _ground_color(vertex: Vector3) -> Color:
	var normal := heightfield.get_normal(vertex.x, vertex.z)
	return heightfield.get_vertex_color(vertex.x, vertex.z, vertex.y, normal)
