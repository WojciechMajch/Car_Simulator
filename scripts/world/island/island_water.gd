class_name IslandWater
extends Node3D
## Lagoons on the southern coast: the natural hollows of the coast zone, filled
## to `water_level` and drawn with the stylized water shader (turquoise in the
## shallows, dark blue in the deep, foam along the shore).
##
## The terrain is not changed. Water fills every connected group of grid points
## below the level that lies mostly in the coast zone, is large enough to read as
## a lagoon and holds no camp and no road below the water line.
## The water has no collision; it is a surface drawn over the existing ground,
## so the car drives through the shallows on the lagoon floor.

const WATER_MATERIAL := "res://resources/materials/water.tres"

var heightfield: IslandHeightfield

@export var water_level: float = 41.45
## Smallest lagoon, in grid points (one point is 12.5 x 12.5 m).
@export var min_points: int = 40
## How strongly a point must belong to the coast zone to hold water.
@export var coast_weight: float = 0.35
## How far a road must stay above the water where it passes a lagoon.
@export var road_freeboard: float = 0.8
@export var draw_distance: float = 3000.0

## Grid points under water, one byte per height sample.
var wet: PackedByteArray = PackedByteArray()
var lagoon_count: int = 0
## Centre of each lagoon at the water level.
var centres: Array[Vector3] = []


func build(field: IslandHeightfield) -> void:
	heightfield = field
	wet = PackedByteArray()
	wet.resize(field.heights.size())
	wet.fill(0)

	var zones := field.zones
	if zones == null:
		zones = IslandZones.new(field.terrain_seed)
		field.zones = zones

	var stride := field.cols + 1
	var visited := PackedByteArray()
	visited.resize(field.heights.size())
	visited.fill(0)

	var material := IslandMaterials.load_or(WATER_MATERIAL, _fallback_material())

	for j in field.rows + 1:
		for i in field.cols + 1:
			var start := j * stride + i
			if visited[start] != 0 or not _is_low(i, j):
				continue
			var group := _flood(i, j, visited)
			if not _acceptable(group):
				continue
			for cell in group:
				wet[cell] = 1
			_build_lagoon(group, material)
			lagoon_count += 1

	print("[IslandWater] %d lagoons at %.2f m: %s" % [lagoon_count, water_level, str(centres.map(func(c: Vector3) -> Vector2i: return Vector2i(int(c.x), int(c.z))))])


## True when the point at a world position is under water or on its shore line.
func is_wet(x: float, z: float, margin: float = 0.2) -> bool:
	if wet.is_empty():
		return false
	var column := clampi(int(floor((x + heightfield.width * 0.5) / heightfield.cell_x)), 0, heightfield.cols - 1)
	var row := clampi(int(floor((z + heightfield.depth * 0.5) / heightfield.cell_z)), 0, heightfield.rows - 1)
	var stride := heightfield.cols + 1
	var any := (
		wet[row * stride + column] != 0 or wet[row * stride + column + 1] != 0
		or wet[(row + 1) * stride + column] != 0 or wet[(row + 1) * stride + column + 1] != 0
	)
	return any and heightfield.get_surface_height(x, z) < water_level + margin


func _is_low(i: int, j: int) -> bool:
	var stride := heightfield.cols + 1
	if heightfield.heights[j * stride + i] >= water_level:
		return false
	var x := -heightfield.width * 0.5 + float(i) * heightfield.cell_x
	var z := -heightfield.depth * 0.5 + float(j) * heightfield.cell_z
	return heightfield.basin_distance(x, z) > 0.0


func _flood(i: int, j: int, visited: PackedByteArray) -> PackedInt32Array:
	var stride := heightfield.cols + 1
	var group := PackedInt32Array()
	var stack: Array[Vector2i] = [Vector2i(i, j)]
	visited[j * stride + i] = 1
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		group.append(at.y * stride + at.x)
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := at + step
			if next.x < 0 or next.y < 0 or next.x > heightfield.cols or next.y > heightfield.rows:
				continue
			var index := next.y * stride + next.x
			if visited[index] != 0 or not _is_low(next.x, next.y):
				continue
			visited[index] = 1
			stack.append(next)

	return group


## A hollow becomes a lagoon when it is big enough, mostly coast, and every
## road and camp pad in or beside it lies at least `road_freeboard` above the
## water: a camp's sloped rim may reach the shore, but no camp and no road is
## ever flooded.
func _acceptable(group: PackedInt32Array) -> bool:
	if group.size() < min_points:
		return false
	var stride := heightfield.cols + 1
	var coastal := 0.0
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for cell in group:
		var x := -heightfield.width * 0.5 + float(cell % stride) * heightfield.cell_x
		var z := -heightfield.depth * 0.5 + float(cell / stride) * heightfield.cell_z
		coastal += heightfield.zones.weights(x, z).w
		low = Vector2(minf(low.x, x), minf(low.y, z))
		high = Vector2(maxf(high.x, x), maxf(high.y, z))
	if coastal / float(group.size()) < coast_weight:
		return false

	var reach := 30.0
	for road: Dictionary in heightfield.roads:
		for point: Vector3 in road["points"]:
			if point.x < low.x - reach or point.x > high.x + reach or point.z < low.y - reach or point.z > high.y + reach:
				continue
			if point.y < water_level + road_freeboard:
				return false
	for camp: Dictionary in heightfield.camps:
		var x: float = camp["x"]
		var z: float = camp["z"]
		var radius: float = camp["radius"]
		if x < low.x - radius - reach or x > high.x + radius + reach or z < low.y - radius - reach or z > high.y + radius + reach:
			continue
		if float(camp["height"]) < water_level + road_freeboard:
			return false
	return true


## One flat mesh at the water level over every grid cell that touches the
## lagoon. The shore cells overlap the terrain; the ground above the level hides
## that part, and the shader draws foam where the two meet.
func _build_lagoon(group: PackedInt32Array, material: Material) -> void:
	var stride := heightfield.cols + 1
	var cells := {}
	for cell in group:
		var i := cell % stride
		var j := cell / stride
		for dj in [-1, 0]:
			for di in [-1, 0]:
				var ci: int = i + di
				var cj: int = j + dj
				if ci >= 0 and cj >= 0 and ci < heightfield.cols and cj < heightfield.rows:
					cells[Vector2i(ci, cj)] = true

	var centre := Vector3.ZERO
	for key: Vector2i in cells:
		centre += Vector3(float(key.x), 0.0, float(key.y))
	centre /= float(cells.size())
	var origin := Vector3(
		-heightfield.width * 0.5 + (centre.x + 0.5) * heightfield.cell_x,
		water_level,
		-heightfield.depth * 0.5 + (centre.z + 0.5) * heightfield.cell_z
	)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for key: Vector2i in cells:
		var x0 := -heightfield.width * 0.5 + float(key.x) * heightfield.cell_x - origin.x
		var z0 := -heightfield.depth * 0.5 + float(key.y) * heightfield.cell_z - origin.z
		var x1 := x0 + heightfield.cell_x
		var z1 := z0 + heightfield.cell_z
		var a := Vector3(x0, 0.0, z0)
		var b := Vector3(x1, 0.0, z0)
		var c := Vector3(x0, 0.0, z1)
		var d := Vector3(x1, 0.0, z1)
		# Clockwise seen from above, so the surface faces up.
		for vertex: Vector3 in [a, b, c, b, d, c]:
			st.add_vertex(vertex)

	centres.append(origin)
	var instance := MeshInstance3D.new()
	instance.name = "Lagoon_%d" % lagoon_count
	instance.mesh = st.commit()
	instance.material_override = material
	instance.position = origin
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = draw_distance
	add_child(instance)


func _fallback_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.6, 0.7, 0.8)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.1
	return material
