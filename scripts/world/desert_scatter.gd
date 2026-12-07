class_name DesertScatter
extends Node3D
## Scatters the sparse vegetation and loose rock of the desert over a
## `DesertTerrain`.
##
## Nothing is placed by hand and nothing is placed at random without regard for
## the ground: every instance is rejected unless the terrain is gentle enough,
## the point is clear of the highway corridor and the tracks, and the local
## fertility noise allows it. Instance colours vary a little per plant, and
## everything repeated is a MultiMesh, so the whole wasteland costs a handful of
## draw calls.

@export var terrain: DesertTerrain
@export var scatter_seed: int = 4242
## Vegetation is kept this far outside the highway corridor, in metres.
@export var corridor_clearance: float = 8.0

@export_group("Bushes")
@export var bush_count: int = 1800
## Steepest ground a bush grows on, as `1 - normal.y`.
@export var bush_slope_max: float = 0.35
@export var bush_scale: Vector2 = Vector2(0.7, 1.5)
@export var bush_tint: Color = Color(0.36, 0.34, 0.22)

@export_group("Shrubs")
@export var shrub_count: int = 1500
@export var shrub_slope_max: float = 0.3
@export var shrub_scale: Vector2 = Vector2(0.5, 1.1)
@export var shrub_tint: Color = Color(0.42, 0.4, 0.26)

@export_group("Dead Trees")
@export var tree_count: int = 160
@export var tree_slope_max: float = 0.16
@export var tree_scale: Vector2 = Vector2(0.8, 1.4)
@export var tree_tint: Color = Color(0.35, 0.29, 0.23)

@export_group("Dry Grass")
@export var grass_count: int = 2600
@export var grass_slope_max: float = 0.22
@export var grass_scale: Vector2 = Vector2(0.7, 1.3)
@export var grass_tint: Color = Color(0.55, 0.49, 0.34)

@export_group("Rocks")
@export var rock_count: int = 1100
@export var rock_slope_max: float = 0.55
@export var rock_scale: Vector2 = Vector2(0.6, 2.4)
@export var rock_tint: Color = Color(0.48, 0.4, 0.34)

var _vegetation_material: StandardMaterial3D
var _rock_material: StandardMaterial3D


func _ready() -> void:
	if terrain == null:
		push_warning("DesertScatter has no terrain to scatter over.")
		return

	terrain.build()
	_init_materials()

	_build_bushes()
	_build_shrubs()
	_build_trees()
	_build_grass()
	_build_rocks()


func _init_materials() -> void:
	_vegetation_material = _make_material()
	_rock_material = _make_material()


func _make_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.metallic_specular = 0.0

	return material


func _build_bushes() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	_scatter(
		bush_count, bush_slope_max, bush_scale, bush_tint, 11,
		0.0, -1000.0, 1000.0, 0.0, transforms, colors
	)
	_add_multimesh(_make_bush_mesh(), _vegetation_material, transforms, colors, true)


func _build_shrubs() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	_scatter(
		shrub_count, shrub_slope_max, shrub_scale, shrub_tint, 23,
		0.0, -1000.0, 1000.0, 0.0, transforms, colors
	)
	_add_multimesh(_make_shrub_mesh(), _vegetation_material, transforms, colors, true)


func _build_trees() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	_scatter(
		tree_count, tree_slope_max, tree_scale, tree_tint, 37,
		0.0, -1000.0, 1000.0, 0.1, transforms, colors
	)
	_add_multimesh(_make_tree_mesh(), _vegetation_material, transforms, colors, true)


func _build_grass() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	_scatter(
		grass_count, grass_slope_max, grass_scale, grass_tint, 51,
		0.0, -1000.0, 1000.0, 0.25, transforms, colors
	)
	_add_multimesh(_make_grass_mesh(), _vegetation_material, transforms, colors, false)


func _build_rocks() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	_scatter(
		rock_count, rock_slope_max, rock_scale, rock_tint, 67,
		-0.18, -1000.0, 1000.0, 0.0, transforms, colors
	)
	_add_multimesh(_make_rock_mesh(), _rock_material, transforms, colors, true)


## Tries random points until `count` of them pass the terrain, road, corridor,
## slope and fertility tests.
func _scatter(
	count: int,
	max_slope: float,
	scale_range: Vector2,
	tint: Color,
	seed_offset: int,
	height_offset: float,
	min_elevation: float,
	max_elevation: float,
	min_fertility: float,
	transforms: Array[Transform3D],
	colors: Array[Color]
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed + seed_offset

	var half_width := terrain.world_width * 0.5
	var half_length := terrain.world_length * 0.5
	var clearance := terrain.corridor_width * 0.5 + corridor_clearance
	var max_attempts := maxi(count * 8, 1)
	var placed := 0
	var attempts := 0

	while placed < count and attempts < max_attempts:
		attempts += 1
		var x := rng.randf_range(-half_width + 4.0, half_width - 4.0)
		var z := rng.randf_range(-half_length + 4.0, half_length - 4.0)

		if absf(x) < clearance:
			continue
		if terrain.is_on_road(x, z):
			continue

		var elevation := terrain.get_height(x, z)
		if elevation < min_elevation or elevation > max_elevation:
			continue

		var slope := 1.0 - terrain.get_normal(x, z).y
		if slope > max_slope:
			continue

		var fertility := terrain.get_scrub_density(x, z)
		if fertility < min_fertility:
			continue
		if rng.randf() > 0.25 + 0.75 * fertility:
			continue

		var size := rng.randf_range(scale_range.x, scale_range.y)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
			Vector3(size, size, size)
		)
		var position := Vector3(x, elevation + height_offset * size, z)
		transforms.append(Transform3D(basis, position))

		var shade := rng.randf_range(0.85, 1.15)
		colors.append(Color(tint.r * shade, tint.g * shade, tint.b * shade))
		placed += 1


func _add_multimesh(
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	colors: Array[Color],
	shadows: bool
) -> void:
	if transforms.is_empty():
		return

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not colors.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()

	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
		if multimesh.use_colors:
			multimesh.set_instance_color(index, colors[index])

	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	add_child(instance)


func _make_bush_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_sphere(surface, Vector3(0.0, 0.42, 0.0), Vector3(0.9, 1.0, 0.9))
	_append_sphere(surface, Vector3(0.42, 0.3, 0.12), Vector3(0.55, 0.65, 0.55))
	_append_sphere(surface, Vector3(-0.34, 0.28, -0.18), Vector3(0.5, 0.6, 0.5))

	return surface.commit()


func _make_shrub_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_sphere(surface, Vector3(0.0, 0.28, 0.0), Vector3(0.8, 0.75, 0.8))
	_append_sphere(surface, Vector3(-0.26, 0.18, 0.2), Vector3(0.45, 0.5, 0.45))

	return surface.commit()


## A trunk with three bare branches, built as one mesh so a whole dead tree is
## a single MultiMesh instance.
func _make_tree_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.05
	trunk.bottom_radius = 0.16
	trunk.height = 2.8
	trunk.radial_segments = 5
	trunk.rings = 1
	surface.append_from(trunk, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, 0.0)))

	_append_branch(surface, Vector3(0.0, 2.2, 0.0), -0.9, 0.0)
	_append_branch(surface, Vector3(0.0, 1.9, 0.0), 0.8, 1.4)
	_append_branch(surface, Vector3(0.0, 2.4, 0.0), -1.2, 2.9)

	return surface.commit()


func _append_branch(surface: SurfaceTool, base: Vector3, tilt: float, yaw: float) -> void:
	var branch := CylinderMesh.new()
	branch.top_radius = 0.02
	branch.bottom_radius = 0.06
	branch.height = 1.3
	branch.radial_segments = 4
	branch.rings = 1

	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	surface.append_from(
		branch,
		0,
		Transform3D(basis, base + basis * Vector3(0.0, 0.55, 0.0))
	)


## A tuft of four thin blades leaning out from a common root.
func _make_grass_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.05
	blade.height = 0.6
	blade.radial_segments = 3
	blade.rings = 1

	for index in 4:
		var yaw := TAU * float(index) / 4.0 + 0.4
		var tilt := 0.35 + 0.12 * float(index)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
		surface.append_from(
			blade,
			0,
			Transform3D(basis, basis * Vector3(0.0, 0.3, 0.0))
		)

	return surface.commit()


func _make_rock_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 5
	rock.rings = 2
	surface.append_from(rock, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)))

	return surface.commit()


func _append_sphere(surface: SurfaceTool, offset: Vector3, scale: Vector3) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 6
	sphere.rings = 3
	surface.append_from(sphere, 0, Transform3D(Basis.IDENTITY.scaled(scale), offset))
