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
var paved_lift: float = 0.012
var gravel_lift: float = 0.04
var dirt_lift: float = 0.05
var rut_lift: float = 0.065
## Spacing of the ribbon vertices along and across the road, in metres.
var ribbon_step: float = 2.5

var _concrete: Material
var _gravel: Material
var _dirt: Material
var _rut: Material
var _shoulder: Material
const PAVED_CELL := 40.0

var _paved_grid: Dictionary = {}
var _paved: Array[Dictionary] = []
## Width of the loose strip beside gravel roads, in metres.
var shoulder_width: float = 1.8
## Kept below the road's own lift, so the road edge draws on top of it.
var shoulder_lift: float = 0.02

@export_group("Look")
var concrete_color: Color = Color(0.68, 0.695, 0.725)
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
	for road: Dictionary in field.roads:
		if int(road["surface"]) == IslandHeightfield.Surface.PAVED:
			_paved.append(road)
	_index_paved()

	for road: Dictionary in field.roads:
		if int(road["surface"]) == IslandHeightfield.Surface.PAVED:
			_build_road(road)
			continue
		# A lesser road that meets or crosses the concrete stops at its edge
		# instead of being painted over it.
		for run in _outside_paved(road["points"]):
			var piece := road.duplicate()
			piece["points"] = run
			_build_road(piece)


## Splits a road's centreline into the runs that lie outside every paved road,
## each ended exactly at the concrete's edge.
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
func _index_paved() -> void:
	_paved_grid.clear()
	for road: Dictionary in _paved:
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


## The point between `a` and `b` where the line meets the concrete's edge.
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
	_concrete = IslandMaterials.load_or(IslandMaterials.ROAD_CONCRETE, _make_material(concrete_color))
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
			_add_ribbon(points, width, paved_lift, 0.0, _concrete)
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

	# Fit whole paint repeats around a closed loop.
	if material == _concrete and centres[0].is_equal_approx(centres[-1]):
		var scale_factor := roundf(along[-1] / 12.0) * 12.0 / along[-1]
		for row in count:
			along[row] *= scale_factor

	var columns := maxi(1, int(ceil(width / ribbon_step)))
	var half := width * 0.5

	# One grid of vertices, rows along the road and columns across it.
	var grid := PackedVector3Array()
	grid.resize(count * (columns + 1))
	# The terrain colour per grid vertex, computed once: each vertex is used by
	# up to six triangles.
	var colors := PackedColorArray()
	colors.resize(grid.size())
	for row in count:
		for column in columns + 1:
			var across := offset - half + width * float(column) / float(columns)
			var vertex := centres[row] + laterals[row] * across
			vertex.y = _ground_under(vertex, laterals[row]) + lift
			grid[row * (columns + 1) + column] = vertex
			colors[row * (columns + 1) + column] = _ground_color(vertex)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for row in count - 1:
		for column in columns:
			var ia := row * (columns + 1) + column
			var ic := ia + columns + 1
			var a := grid[ia]
			var b := grid[ia + 1]
			var c := grid[ic]
			var d := grid[ic + 1]
			var u0 := float(column) / float(columns)
			var u1 := float(column + 1) / float(columns)
			var uv_a := Vector2(u0, along[row])
			var uv_b := Vector2(u1, along[row])
			var uv_c := Vector2(u0, along[row + 1])
			var uv_d := Vector2(u1, along[row + 1])
			_add_quad(surface, [a, b, c, d], [uv_a, uv_b, uv_c, uv_d], [colors[ia], colors[ia + 1], colors[ic], colors[ic + 1]])

		if (row + 1) % 160 == 0 or row == count - 2:
			_finish_strip(surface, material)
			surface = SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish_strip(surface: SurfaceTool, material: Material) -> void:
	var mesh := surface.commit()
	if mesh == null:
		return

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.visibility_range_end = 1050.0
	instance.material_override = material
	# Road decals project onto this layer as well as the default one.
	if material != _concrete:
		instance.layers = 1 | IslandDetails.DECAL_LAYER
	add_child(instance)

	# Ribbons are rendered just above the physical terrain. A dedicated query
	# shape identifies the topmost visible surface for smoke color and marks.
	if material != _rut:
		var kind: TireSurface.Kind = (
			TireSurface.Kind.ASPHALT if material == _concrete else TireSurface.Kind.DIRT
		)
		TireSurface.add_proxy(instance, mesh.create_trimesh_shape(), kind)


## The terrain surface at a vertex, raised by how much the ground bulges above
## the ribbon's edges around it.
##
## The terrain is flat triangles, so between two ribbon vertices it can only rise
## above the straight edge joining them where it is convex: on a crest or over a
## crease of the grid. For each of the eight neighbours (along, across and the
## diagonals) this measures the ground at the middle of that edge against the
## edge's midpoint and lifts the vertex by the largest excess. A steady slope has
## no excess, so the ribbon does not float on hills.
func _ground_under(vertex: Vector3, lateral: Vector3) -> float:
	var forward := Vector3(lateral.z, 0.0, -lateral.x)
	var centre := heightfield.get_surface_height(vertex.x, vertex.z)
	var excess := 0.0
	for direction: Vector3 in [
		forward, -forward, lateral, -lateral,
		forward + lateral, forward - lateral, -forward + lateral, -forward - lateral,
	]:
		var reach := direction * ribbon_step
		var far := heightfield.get_surface_height(vertex.x + reach.x, vertex.z + reach.z)
		var middle := heightfield.get_surface_height(vertex.x + reach.x * 0.5, vertex.z + reach.z * 0.5)
		excess = maxf(excess, middle - (centre + far) * 0.5)

	return centre + excess * 2.0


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


## `corners` and `uvs` are `[a, b, c, d]`: `a`/`b` the left/right edge at one
## end of the segment, `c`/`d` at the other.
func _add_quad(surface: SurfaceTool, corners: Array, uvs: Array, colors: Array) -> void:
	var a: Vector3 = corners[0]
	var b: Vector3 = corners[1]
	var c: Vector3 = corners[2]
	var d: Vector3 = corners[3]
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.000001:
		normal = Vector3.UP
	else:
		normal = normal.normalized()
	if normal.y < 0.0:
		normal = -normal

	_add_vertex(surface, a, normal, uvs[0], colors[0])
	_add_vertex(surface, c, normal, uvs[2], colors[2])
	_add_vertex(surface, b, normal, uvs[1], colors[1])
	_add_vertex(surface, b, normal, uvs[1], colors[1])
	_add_vertex(surface, c, normal, uvs[2], colors[2])
	_add_vertex(surface, d, normal, uvs[3], colors[3])


func _add_vertex(surface: SurfaceTool, vertex: Vector3, normal: Vector3, uv: Vector2, color: Color) -> void:
	surface.set_normal(normal)
	surface.set_uv(uv)
	surface.set_color(color)
	surface.add_vertex(vertex)


## The terrain colour under a point, which the road edge fades into.
func _ground_color(vertex: Vector3) -> Color:
	var normal := heightfield.get_normal(vertex.x, vertex.z)
	return heightfield.get_vertex_color(vertex.x, vertex.z, vertex.y, normal)
