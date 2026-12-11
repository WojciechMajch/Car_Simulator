class_name IslandScatter
extends Node3D
## Instances the sparse desert cover over the island: bushes, shrubs, dry grass,
## dead trees, loose rock and the larger boulders around the mountain feet.
##
## Every instance is rejected unless the ground is basin floor, gentle enough,
## clear of the roads, the camps and the perimeter range, and fertile enough for
## its layer, so nothing floats on a cliff or grows down the middle of the
## highway. Everything repeated is one `MultiMesh`, which keeps the whole island's
## cover to a handful of draw calls.

var heightfield: IslandHeightfield

@export var scatter_seed: int = 4242
## Vegetation keeps this far from the foot of the perimeter range, in metres.
@export var rim_clearance: float = 40.0

@export_group("Counts")
@export var bush_count: int = 4200
@export var shrub_count: int = 3600
@export var grass_count: int = 7000
@export var tree_count: int = 420
@export var rock_count: int = 3200
@export var boulder_count: int = 520

@export_group("Look")
@export var bush_tint: Color = Color(0.35, 0.33, 0.21)
@export var shrub_tint: Color = Color(0.42, 0.4, 0.26)
@export var grass_tint: Color = Color(0.56, 0.5, 0.34)
@export var tree_tint: Color = Color(0.36, 0.3, 0.24)
@export var rock_tint: Color = Color(0.48, 0.4, 0.34)
@export var boulder_tint: Color = Color(0.55, 0.44, 0.36)

var _vegetation_material: StandardMaterial3D


func build(field: IslandHeightfield) -> void:
	if field == null:
		push_error("IslandScatter: no height field.")
		return

	heightfield = field
	_init_materials()

	_build_bushes()
	_build_shrubs()
	_build_grass()
	_build_trees()
	_build_rocks()
	_build_boulders()


func _init_materials() -> void:
	_vegetation_material = StandardMaterial3D.new()
	_vegetation_material.albedo_color = Color.WHITE
	_vegetation_material.vertex_color_use_as_albedo = true
	_vegetation_material.roughness = 1.0
	_vegetation_material.metallic_specular = 0.0


func _build_bushes() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.55
	mesh.height = 0.8
	mesh.radial_segments = 7
	mesh.rings = 3

	_scatter(
		"Bushes", mesh, bush_count, 0.34, Vector2(0.7, 1.6), bush_tint, 11, 0.18, 0.0, false
	)


func _build_shrubs() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.38
	mesh.height = 0.5
	mesh.radial_segments = 6
	mesh.rings = 2

	_scatter(
		"Shrubs", mesh, shrub_count, 0.3, Vector2(0.6, 1.2), shrub_tint, 23, 0.1, 0.0, false
	)


func _build_grass() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.22
	mesh.height = 0.75
	mesh.radial_segments = 4
	mesh.rings = 1

	_scatter(
		"DryGrass", mesh, grass_count, 0.24, Vector2(0.8, 1.5), grass_tint, 51, 0.24, 0.0, false
	)


func _build_trees() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.07
	mesh.bottom_radius = 0.18
	mesh.height = 2.8
	mesh.radial_segments = 5
	mesh.rings = 1

	_scatter(
		"DeadTrees", mesh, tree_count, 0.16, Vector2(0.8, 1.5), tree_tint, 37, 0.42, 0.0, false
	)


func _build_rocks() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.55
	mesh.height = 0.95
	mesh.radial_segments = 5
	mesh.rings = 3

	_scatter(
		"Rocks", mesh, rock_count, 0.55, Vector2(0.5, 2.2), rock_tint, 67, 0.0, -0.2, false
	)


func _build_boulders() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.5
	mesh.height = 2.1
	mesh.radial_segments = 6
	mesh.rings = 4

	_scatter(
		"Boulders", mesh, boulder_count, 0.62, Vector2(0.8, 2.4), boulder_tint, 83, 0.0, -0.45, true
	)


## Rejection-samples `count` instances of one layer over the island.
func _scatter(
	node_name: String,
	mesh: Mesh,
	count: int,
	slope_max: float,
	scale_range: Vector2,
	tint: Color,
	seed_offset: int,
	min_fertility: float,
	sink: float,
	solid: bool
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed + seed_offset

	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var max_attempts := maxi(count * 10, 1)
	var attempts := 0

	while transforms.size() < count and attempts < max_attempts:
		attempts += 1
		var x := rng.randf_range(-heightfield.width * 0.5 + 6.0, heightfield.width * 0.5 - 6.0)
		var z := rng.randf_range(-heightfield.depth * 0.5 + 6.0, heightfield.depth * 0.5 - 6.0)

		if heightfield.basin_distance(x, z) < rim_clearance:
			continue
		if heightfield.is_on_road(x, z) or heightfield.is_in_camp(x, z):
			continue
		if heightfield.get_scrub_density(x, z) < min_fertility:
			continue

		var height := heightfield.get_height(x, z)
		var normal := heightfield.get_normal(x, z)
		if 1.0 - normal.y > slope_max:
			continue

		var scale_value := rng.randf_range(scale_range.x, scale_range.y)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		basis = basis.rotated(Vector3.RIGHT, rng.randf_range(-0.08, 0.08))
		basis = basis.scaled(Vector3(
			scale_value,
			scale_value * rng.randf_range(0.8, 1.25),
			scale_value
		))
		transforms.append(Transform3D(
			basis,
			Vector3(x, height + sink, z)
		))

		var shade := rng.randf_range(0.84, 1.14)
		colors.append(Color(tint.r * shade, tint.g * shade, tint.b * shade))

	if transforms.is_empty():
		return

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()

	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
		multimesh.set_instance_color(index, colors[index])

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = _vegetation_material
	add_child(instance)

	if node_name == "DryGrass":
		_add_grass_surface(transforms)

	if solid:
		# A MultiMesh carries no physics, so the boulders were scenery the car
		# drove straight through. Their triangles become one concave shape: the
		# collision matches what is drawn, and the whole layer costs one body.
		# The smaller rocks stay decorative on purpose.
		var triangles := IslandCollision.instance_triangles(mesh, transforms)
		IslandCollision.add_trimesh(self, node_name + "Collision", triangles)


## One query mesh for the visible grass clumps. The terrain remains the solid
## collider under the wheels.
func _add_grass_surface(transforms: Array[Transform3D]) -> void:
	var faces := PackedVector3Array()
	for pose: Transform3D in transforms:
		var radius: float = pose.basis.x.length() * 0.38
		var x: float = pose.origin.x
		var z: float = pose.origin.z
		var a := _grass_corner(x - radius, z - radius)
		var b := _grass_corner(x + radius, z - radius)
		var c := _grass_corner(x - radius, z + radius)
		var d := _grass_corner(x + radius, z + radius)
		faces.append_array(PackedVector3Array([a, b, c, b, d, c]))

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	TireSurface.add_proxy(self, shape, TireSurface.Kind.GRASS)


func _grass_corner(x: float, z: float) -> Vector3:
	return Vector3(x, heightfield.get_surface_height(x, z) + 0.06, z)
