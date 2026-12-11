class_name IslandBackdrop
extends Node3D
## The ranges beyond the playable map: a coarse band of mountain silhouettes
## around the basin, so the skyline over the perimeter range is more desert
## instead of the cut edge of the terrain mesh.
##
## It is scenery only. It carries no collision and casts no shadow, and it is
## sampled far more coarsely than the map, because nobody can walk on it: it only
## has to read as distant country from inside the basin, through the haze.
##
## Its grid is aligned so the edge of the map falls exactly on a grid line, and
## every cell inside the map rectangle is skipped. The band therefore never
## overlaps the playable terrain, so the two can never flicker against each
## other.

var heightfield: IslandHeightfield

@export_group("Reach")
## How far past the edge of the map the backdrop reaches, in metres.
@export var band: float = 3600.0
## Sample spacing of the backdrop, in metres.
@export var cell_size: float = 240.0

@export_group("Look")
## Height of the distant ridges above the basin floor, in metres.
@export var crest_min: float = 320.0
@export var crest_max: float = 720.0
## How far the backdrop is tinted towards the fog colour. The engine's fog does
## most of the work; this keeps the far side of the band from ending in a hard
## silhouette.
@export var haze_color: Color = Color(0.7, 0.75, 0.88)
@export_range(0.0, 1.0) var haze: float = 0.35

var _ridge := FastNoiseLite.new()


func build(field: IslandHeightfield) -> void:
	if field == null:
		push_error("IslandBackdrop: no height field.")
		return

	heightfield = field
	_init_noise()
	_build_surface()


func _init_noise() -> void:
	_ridge.seed = 7171
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 0.00042
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 4


## Height of the distant ground at a world position, in metres. It starts just
## above the basin floor at the edge of the map, where the perimeter range hides
## it, and climbs into ridges further out.
func _height(x: float, z: float) -> float:
	var outside := maxf(
		absf(x) - heightfield.width * 0.5,
		absf(z) - heightfield.depth * 0.5
	)
	var rise := smoothstep(120.0, 1600.0, outside)
	var ridge := 0.5 + 0.5 * _ridge.get_noise_2d(x, z)

	return heightfield.plateau_level + 40.0 + lerpf(crest_min, crest_max, ridge) * rise


func _build_surface() -> void:
	var half_x := heightfield.width * 0.5
	var half_z := heightfield.depth * 0.5
	# Snapped so the map edge is a grid line: a band cell is then either wholly
	# inside the map, and skipped, or wholly outside it.
	var inside_cells_x := maxi(1, int(round(heightfield.width / cell_size)))
	var inside_cells_z := maxi(1, int(round(heightfield.depth / cell_size)))
	var step_x := heightfield.width / float(inside_cells_x)
	var step_z := heightfield.depth / float(inside_cells_z)
	var ring_x := maxi(1, int(round(band / step_x)))
	var ring_z := maxi(1, int(round(band / step_z)))
	var cells_x := inside_cells_x + ring_x * 2
	var cells_z := inside_cells_z + ring_z * 2
	var stride := cells_x + 1

	# The band is sampled first, because every vertex normal needs the heights on
	# both sides of it.
	var grid := PackedFloat32Array()
	grid.resize(stride * (cells_z + 1))
	for j in cells_z + 1:
		var z := -half_z + float(j - ring_z) * step_z
		for i in stride:
			var x := -half_x + float(i - ring_x) * step_x
			grid[j * stride + i] = _height(x, z)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	for j in cells_z:
		var z0 := -half_z + float(j - ring_z) * step_z
		var z1 := z0 + step_z
		for i in cells_x:
			var x0 := -half_x + float(i - ring_x) * step_x
			var x1 := x0 + step_x

			var inside := (
				i >= ring_x
				and i < ring_x + inside_cells_x
				and j >= ring_z
				and j < ring_z + inside_cells_z
			)
			if inside:
				continue

			var base := vertices.size()
			for corner in 4:
				var gi := i + (1 if corner % 2 == 1 else 0)
				var gj := j + (1 if corner >= 2 else 0)
				var cx := x0 if corner % 2 == 0 else x1
				var cz := z0 if corner < 2 else z1
				var height: float = grid[gj * stride + gi]
				var normal := _normal(grid, gi, gj, stride, cells_x, cells_z, step_x, step_z)
				vertices.append(Vector3(cx, height, cz))
				normals.append(normal)
				colors.append(_color(cx, cz, height, normal))

			indices.append(base)
			indices.append(base + 1)
			indices.append(base + 2)
			indices.append(base + 1)
			indices.append(base + 3)
			indices.append(base + 2)

	if vertices.is_empty():
		return

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var instance := MeshInstance3D.new()
	instance.name = "DistantRanges"
	instance.mesh = mesh
	instance.material_override = _make_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _normal(
	grid: PackedFloat32Array,
	i: int,
	j: int,
	stride: int,
	cells_x: int,
	cells_z: int,
	step_x: float,
	step_z: float
) -> Vector3:
	var left := grid[j * stride + maxi(i - 1, 0)]
	var right := grid[j * stride + mini(i + 1, cells_x)]
	var back := grid[maxi(j - 1, 0) * stride + i]
	var front := grid[mini(j + 1, cells_z) * stride + i]

	return Vector3(
		(left - right) / (2.0 * step_x),
		1.0,
		(back - front) / (2.0 * step_z)
	).normalized()


## The basin palette, pushed towards the haze colour, so the far ranges belong to
## the same desert as the map instead of reading as a separate world.
func _color(x: float, z: float, height: float, normal: Vector3) -> Color:
	return heightfield.get_vertex_color(x, z, height, normal).lerp(haze_color, haze)


## The same stylized terrain material as the basin, so the far ranges share its
## colour handling; the old flat material is the fallback.
func _make_material() -> Material:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.metallic_specular = 0.04
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	return IslandMaterials.load_or(IslandMaterials.TERRAIN, material)
