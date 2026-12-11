class_name IslandScatter
extends Node3D
## Instances the island's plant cover and loose rock: grass tufts, bushes and
## shrubs everywhere, and zone-typical trees: cacti in the desert, round trees on
## the steppe, pines in the forest and palms on the coast, plus angular rocks and
## the larger boulders around the mountain feet.
##
## Every instance is rejected unless the ground is basin floor, gentle enough,
## clear of the roads, the camps and the perimeter range, and fertile enough for
## its layer, so nothing floats on a cliff or grows down the middle of the
## highway. Trees also keep a clearance from the road edge, since their crowns
## overhang.
##
## Each layer is cut into square cells of `cell_size` metres, and every cell is
## its own `MultiMeshInstance3D` placed at the cell centre with a visibility
## range, so only the cells near the camera are drawn: grass close by, trees and
## boulders further out. The meshes are chunky low-poly shapes from
## `IslandMeshes`.

var heightfield: IslandHeightfield

const GRASS_MATERIAL := "res://resources/materials/grass.tres"
const VEGETATION_MATERIAL := "res://resources/materials/vegetation_toon.tres"
const FOLIAGE_MATERIAL := "res://resources/materials/foliage_wind.tres"

@export var scatter_seed: int = 4242
## Vegetation keeps this far from the foot of the perimeter range, in metres.
@export var rim_clearance: float = 40.0
## Side of one scatter cell, in metres.
@export var cell_size: float = 250.0

@export_group("Counts")
@export var bush_count: int = 4200
@export var shrub_count: int = 3600
@export var grass_count: int = 70000
## Extra tufts grown around each placed grass tuft, within `grass_clump_radius`.
@export var grass_clump_size: int = 6
@export var grass_clump_radius: float = 2.6
## Half the side of the grass tyre-surface quad around each clump centre, in
## metres at scale 1 (the clumps spread 2.6 m; the dense core is reported).
@export var grass_surface_half_size: float = 1.6
@export var cactus_count: int = 900
@export var round_tree_count: int = 900
@export var pine_count: int = 2600
@export var palm_count: int = 380
@export var rock_count: int = 3200
@export var boulder_count: int = 520
## Flower patches on the meadows; each grows `flowers_per_patch` small clusters.
@export var flower_patch_count: int = 3200
@export var flowers_per_patch: int = 16
@export var stump_count: int = 260
@export var log_count: int = 200

@export_group("Draw distance")
## How far each layer is drawn from the camera, in metres. The cell visibility
## range adds half a cell diagonal on top, because it is measured from the cell
## centre. Grass also shrinks out in its shader (`fade_end` in `grass.tres`),
## which should match `grass_distance`.
@export var grass_distance: float = 130.0
@export var shrub_distance: float = 260.0
@export var bush_distance: float = 420.0
@export var rock_distance: float = 380.0
@export var tree_distance: float = 1100.0
@export var boulder_distance: float = 1300.0
@export var deadwood_distance: float = 450.0

@export_group("Look")
## Zone tints, as `(desert, steppe, forest, coast)` sRGB colours.
@export var grass_tints: PackedColorArray = PackedColorArray([
	Color(0.86, 0.72, 0.46), Color(0.78, 0.86, 0.44), Color(0.46, 0.74, 0.32), Color(0.8, 0.84, 0.58),
])
@export var bush_tints: PackedColorArray = PackedColorArray([
	Color(0.6, 0.6, 0.36), Color(0.5, 0.62, 0.3), Color(0.28, 0.5, 0.24), Color(0.48, 0.6, 0.42),
])
@export var rock_tints: PackedColorArray = PackedColorArray([
	Color(0.86, 0.6, 0.48), Color(0.78, 0.74, 0.68), Color(0.66, 0.68, 0.66), Color(0.9, 0.86, 0.78),
])

## Footprints to keep clear, as `Vector3(x, z, radius)` (the landmarks). The
## boulders ignore them, so their placement and collision never change.
var exclusions: Array[Vector3] = []
## The lagoons; nothing but boulders stands in the water.
var water: IslandWater

var _foliage_material: Material
## Colour jitter only: kept apart from the placement generators so the tint can
## change without moving a single instance.
var _tint_rng := RandomNumberGenerator.new()

var _vegetation_material: Material
var _grass_material: Material


func build(field: IslandHeightfield) -> void:
	if field == null:
		push_error("IslandScatter: no height field.")
		return

	heightfield = field
	_tint_rng.seed = scatter_seed + 31337
	_init_materials()

	_build_bushes()
	_build_shrubs()
	_build_grass()
	_build_trees()
	_build_rocks()
	_build_boulders()
	_build_flowers()
	_build_deadwood()


func _init_materials() -> void:
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = Color.WHITE
	fallback.vertex_color_use_as_albedo = true
	fallback.vertex_color_is_srgb = true
	fallback.roughness = 1.0
	fallback.metallic_specular = 0.0
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vegetation_material = IslandMaterials.load_or(VEGETATION_MATERIAL, fallback)
	_grass_material = IslandMaterials.load_or(GRASS_MATERIAL, fallback)
	_foliage_material = IslandMaterials.load_or(FOLIAGE_MATERIAL, _vegetation_material)


func _build_bushes() -> void:
	var placed := _place(bush_count, 0.34, Vector2(0.7, 1.6), 11, 0.18, 0.0)
	_tint_by_zone(placed, bush_tints)
	_jitter(placed, 0.1)
	_emit("Bushes", IslandMeshes.bush(11), placed, _foliage_material, bush_distance, true)


func _build_shrubs() -> void:
	var placed := _place(shrub_count, 0.3, Vector2(0.45, 0.85), 23, 0.1, 0.0)
	_tint_by_zone(placed, bush_tints)
	_jitter(placed, 0.1)
	_emit("Shrubs", IslandMeshes.bush(23), placed, _foliage_material, shrub_distance, false)


## Grass grows thickest on the steppe, thinner in the forest and on the coast,
## and only in sparse dry clumps in the desert.
func _build_grass() -> void:
	var placed := _place(
		grass_count, 0.3, Vector2(0.9, 1.7), 51, 0.12, 0.0,
		Vector4(0.25, 1.0, 0.6, 0.55), 6
	)
	# The clump centres, before the clumps grow, mark where the grass is.
	var clump_centres: Array[Transform3D] = (placed["transforms"] as Array[Transform3D]).duplicate()
	_grow_clumps(placed, grass_clump_size, grass_clump_radius, 51)
	_add_grass_surface(clump_centres)
	_tint_by_zone(placed, grass_tints)
	_jitter(placed, 0.12)
	# Two tuft shapes, alternated, so the meadow does not repeat one silhouette.
	var halves := _split(placed, 2)
	_emit("Grass", IslandMeshes.grass_tuft(51), halves[0], _grass_material, grass_distance, false)
	_emit("GrassB", IslandMeshes.grass_tuft(52, 7), halves[1], _grass_material, grass_distance, false)


func _build_trees() -> void:
	var cacti := _place(cactus_count, 0.14, Vector2(0.8, 1.4), 37, 0.0, -0.05,
		Vector4(1.0, 0.06, 0.0, 0.0), 14, 3.0)
	_shade(cacti, 0.9, 1.08)
	_tree_tints(cacti)
	_emit("Cacti", IslandMeshes.cactus(37), cacti, _foliage_material, tree_distance, true)

	var round_trees := _place(round_tree_count, 0.16, Vector2(0.8, 1.5), 41, 0.2, -0.05,
		Vector4(0.0, 0.7, 0.3, 0.08), 10, 6.0)
	_shade(round_trees, 0.85, 1.1)
	_tree_tints(round_trees)
	_emit("RoundTrees", IslandMeshes.round_tree(41), round_trees, _foliage_material, tree_distance, true)

	var pines := _place(pine_count, 0.2, Vector2(1.1, 2.1), 43, 0.08, -0.05,
		Vector4(0.0, 0.03, 1.0, 0.0), 12, 6.0)
	_shade(pines, 0.85, 1.12)
	_tree_tints(pines)
	_emit("Pines", IslandMeshes.pine(43), pines, _foliage_material, tree_distance, true)

	var palms := _place(palm_count, 0.16, Vector2(0.85, 1.3), 47, 0.0, -0.05,
		Vector4(0.0, 0.0, 0.0, 1.0), 40, 6.0)
	_shade(palms, 0.9, 1.08)
	_tree_tints(palms)
	_emit("Palms", IslandMeshes.palm(47), palms, _foliage_material, tree_distance, true)


## Same placement as before the restyle; only the shape and tint changed.
func _build_rocks() -> void:
	var placed := _place(rock_count, 0.55, Vector2(0.5, 2.2), 67, 0.0, -0.2)
	_tint_by_zone(placed, rock_tints)
	var halves := _split(placed, 2)
	var radius := Vector3(0.6, 0.46, 0.6)
	_emit("Rocks", IslandMeshes.rock(67, radius), halves[0], _vegetation_material, rock_distance, true)
	_emit("RocksB", IslandMeshes.rock(68, radius), halves[1], _vegetation_material, rock_distance, true)


## The boulders keep exactly the placement and the collision they had before:
## the collider is still built from the original sphere mesh at the same
## transforms. Only the drawn shape is new, an angular rock kept inside that
## sphere so the car never meets an invisible wall.
func _build_boulders() -> void:
	var placed := _place(boulder_count, 0.62, Vector2(0.8, 2.4), 83, 0.0, -0.45)
	_tint_by_zone(placed, rock_tints)

	var drawn := IslandMeshes.rock(83, Vector3(1.5, 1.05, 1.5), 0.2, 1.0)
	_emit("Boulders", drawn, placed, _vegetation_material, boulder_distance, true, true)

	var collider := SphereMesh.new()
	collider.radius = 1.5
	collider.height = 2.1
	collider.radial_segments = 6
	collider.rings = 4
	# A MultiMesh carries no physics, so the boulders were scenery the car
	# drove straight through. Their triangles become one concave shape: the
	# collision matches what is drawn, and the whole layer costs one body.
	# The smaller rocks stay decorative on purpose.
	var triangles := IslandCollision.instance_triangles(collider, placed["transforms"])
	IslandCollision.add_trimesh(self, "BouldersCollision", triangles)


## Small flower patches on the steppe and in forest clearings, fewer on the
## coast: each patch is one colour, grown as a clump of small clusters. They use
## the grass material, so they sway and fade out with the grass.
func _build_flowers() -> void:
	var patches := _place(flower_patch_count, 0.22, Vector2(0.9, 1.3), 61, 0.15, 0.0,
		Vector4(0.0, 1.0, 0.6, 0.25), 8, 3.0)
	var colors := [Color(1.0, 0.86, 0.25), Color(1.0, 0.98, 0.94), Color(0.78, 0.5, 0.95), Color(1.0, 0.55, 0.62)]
	var groups: Array[Dictionary] = _split(patches, colors.size())
	for index in colors.size():
		var group := groups[index]
		_grow_clumps(group, flowers_per_patch, 3.5, 62 + index)
		_jitter(group, 0.06)
		var mesh := IslandMeshes.flower_cluster(63 + index, colors[index])
		_emit("Flowers%d" % index, mesh, group, _grass_material, grass_distance, false)


## Tree stumps and fallen logs in the forest and on the steppe.
func _build_deadwood() -> void:
	var stumps := _place(stump_count, 0.2, Vector2(0.8, 1.3), 71, 0.05, -0.02,
		Vector4(0.0, 0.35, 1.0, 0.1), 20, 4.0)
	_shade(stumps, 0.85, 1.1)
	_emit("Stumps", IslandMeshes.stump(71), stumps, _vegetation_material, deadwood_distance, true)

	var logs := _place(log_count, 0.16, Vector2(0.8, 1.2), 73, 0.05, -0.05,
		Vector4(0.0, 0.3, 1.0, 0.1), 20, 5.0)
	_shade(logs, 0.85, 1.1)
	# A log lies flat: drop the small random pitch the placement gives every
	# instance, keep its heading and scale.
	var transforms: Array[Transform3D] = logs["transforms"]
	for index in transforms.size():
		var xform := transforms[index]
		var scale := xform.basis.get_scale()
		var heading := xform.basis.get_euler().y
		xform.basis = Basis(Vector3.UP, heading).scaled(Vector3(scale.x, scale.x, scale.x))
		transforms[index] = xform
	_emit("Logs", IslandMeshes.fallen_log(73), logs, _vegetation_material, deadwood_distance, true)


## Random colour variation per instance: brightness and a slight warm/cool and
## green/yellow drift, `amount` at most.
func _jitter(placed: Dictionary, amount: float) -> void:
	var colors: Array[Color] = placed["colors"]
	for index in colors.size():
		var c := colors[index]
		var warm := _tint_rng.randf_range(-amount, amount)
		var green := _tint_rng.randf_range(-amount, amount) * 0.8
		var light := 1.0 + _tint_rng.randf_range(-amount, amount) * 0.6
		colors[index] = Color(
			c.r * light * (1.0 + warm),
			c.g * light * (1.0 + green),
			c.b * light * (1.0 - warm)
		)


## Trees get one of a few foliage moods (fresh, yellowed, blue-green, a hint of
## autumn) on top of their shade, so a stand never looks cloned.
func _tree_tints(placed: Dictionary) -> void:
	var moods := [
		Color(1.0, 1.0, 1.0), Color(1.08, 1.04, 0.84), Color(0.9, 1.0, 1.06), Color(1.12, 0.94, 0.78),
	]
	var weights := [0.45, 0.25, 0.2, 0.1]
	var colors: Array[Color] = placed["colors"]
	for index in colors.size():
		var roll := _tint_rng.randf()
		var mood: Color = moods[0]
		for k in moods.size():
			roll -= float(weights[k])
			if roll <= 0.0:
				mood = moods[k]
				break
		colors[index] = Color(colors[index].r * mood.r, colors[index].g * mood.g, colors[index].b * mood.b)
	_jitter(placed, 0.05)


## Rejection-samples `count` instances of one layer over the island and returns
## `{"transforms": Array[Transform3D], "colors": Array[Color]}`.
##
## Without `zone_density` (all zero) the random sequence is exactly the one the
## island has always used, so the rocks and boulders land where they always did.
## With it, an instance is kept with the probability `zone_density` gives for the
## zone weights at its position; that draw comes from a separate generator so it
## never shifts the main sequence. `road_clearance` also rejects points within
## that many metres of a road.
func _place(
	count: int,
	slope_max: float,
	scale_range: Vector2,
	seed_offset: int,
	min_fertility: float,
	sink: float,
	zone_density: Vector4 = Vector4.ZERO,
	attempt_factor: int = 10,
	road_clearance: float = 0.0
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed + seed_offset
	var zone_rng := RandomNumberGenerator.new()
	zone_rng.seed = scatter_seed + seed_offset + 100003
	var use_zones := zone_density != Vector4.ZERO
	var zones := heightfield.zones
	if zones == null:
		zones = IslandZones.new(heightfield.terrain_seed)
		heightfield.zones = zones

	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var max_attempts := maxi(count * attempt_factor, 1)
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
		if use_zones and zone_rng.randf() > zones.weights(x, z).dot(zone_density):
			continue
		if road_clearance > 0.0 and not _clear_of_roads(x, z, road_clearance):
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
		colors.append(Color(shade, shade, shade))

	return {"transforms": transforms, "colors": colors}


## Adds `size` smaller tufts around every placed instance, so grass grows in
## dense clumps instead of single tufts spread thin. Cheap compared with full
## rejection sampling: a clump tuft only checks that it is off the road and out
## of the camps.
func _grow_clumps(placed: Dictionary, size: int, radius: float, seed_offset: int) -> void:
	if size <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed + seed_offset + 200003
	var transforms: Array[Transform3D] = placed["transforms"]
	var colors: Array[Color] = placed["colors"]
	var seeds := transforms.size()

	for index in seeds:
		var origin := transforms[index].origin
		var shade := colors[index].r
		for k in size:
			var angle := rng.randf_range(0.0, TAU)
			var reach := sqrt(rng.randf()) * radius
			var x := origin.x + cos(angle) * reach
			var z := origin.z + sin(angle) * reach
			if heightfield.is_on_road(x, z) or heightfield.is_in_camp(x, z):
				continue
			if water != null and water.is_wet(x, z):
				continue
			var scale_value := rng.randf_range(0.6, 1.25)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
				Vector3(scale_value, scale_value * rng.randf_range(0.8, 1.3), scale_value)
			)
			transforms.append(Transform3D(basis, Vector3(x, heightfield.get_height(x, z), z)))
			var variation := clampf(shade * rng.randf_range(0.92, 1.08), 0.8, 1.2)
			colors.append(Color(variation, variation, variation))


## True when no road lies within `radius` metres of the point.
func _clear_of_roads(x: float, z: float, radius: float) -> bool:
	for offset: Vector2 in [
		Vector2(radius, 0.0), Vector2(-radius, 0.0), Vector2(0.0, radius), Vector2(0.0, -radius),
	]:
		if heightfield.is_on_road(x + offset.x, z + offset.y):
			return false

	return true


## Multiplies each instance's shade by the zone tint at its position.
func _tint_by_zone(placed: Dictionary, tints: PackedColorArray) -> void:
	var zones := heightfield.zones
	var transforms: Array[Transform3D] = placed["transforms"]
	var colors: Array[Color] = placed["colors"]
	for index in transforms.size():
		var origin := transforms[index].origin
		var w := zones.weights(origin.x, origin.z)
		var tint := tints[0] * w.x + tints[1] * w.y + tints[2] * w.z + tints[3] * w.w
		var shade := colors[index].r
		colors[index] = Color(tint.r * shade, tint.g * shade, tint.b * shade)


## Narrows the per-instance shade to `low..high`, for meshes that carry their own
## colours (trees), so the variation stays subtle.
func _shade(placed: Dictionary, low: float, high: float) -> void:
	var colors: Array[Color] = placed["colors"]
	for index in colors.size():
		var t := inverse_lerp(0.84, 1.14, colors[index].r)
		var value := lerpf(low, high, t)
		colors[index] = Color(value, value * 1.01, value * 0.98)


func _excluded(origin: Vector3) -> bool:
	for zone: Vector3 in exclusions:
		if Vector2(origin.x - zone.x, origin.z - zone.y).length_squared() < zone.z * zone.z:
			return true

	return false


## Deals the instances round-robin into `parts` layers.
func _split(placed: Dictionary, parts: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for part in parts:
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		result.append({"transforms": transforms, "colors": colors})

	var source_transforms: Array[Transform3D] = placed["transforms"]
	var source_colors: Array[Color] = placed["colors"]
	for index in source_transforms.size():
		var target: Dictionary = result[index % parts]
		var target_transforms: Array[Transform3D] = target["transforms"]
		var target_colors: Array[Color] = target["colors"]
		target_transforms.append(source_transforms[index])
		target_colors.append(source_colors[index])

	return result


## Draws one layer as one `MultiMeshInstance3D` per cell. Each cell sits at its
## own centre with its instances stored relative to it, so its visibility range
## is measured from the cell and not from the island origin.
func _emit(
	node_name: String,
	mesh: Mesh,
	placed: Dictionary,
	material: Material,
	draw_distance: float,
	shadows: bool,
	ignore_exclusions: bool = false
) -> void:
	var transforms: Array[Transform3D] = placed["transforms"]
	var colors: Array[Color] = placed["colors"]
	if transforms.is_empty():
		return

	var cells: Dictionary = {}
	for index in transforms.size():
		var origin := transforms[index].origin
		if not ignore_exclusions and _excluded(origin):
			continue
		if not ignore_exclusions and water != null and water.is_wet(origin.x, origin.z):
			continue
		var key := Vector2i(
			int(floor((origin.x + heightfield.width * 0.5) / cell_size)),
			int(floor((origin.z + heightfield.depth * 0.5) / cell_size))
		)
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		var members: PackedInt32Array = cells[key]
		members.append(index)
		cells[key] = members

	var layer := Node3D.new()
	layer.name = node_name
	add_child(layer)

	var half_diagonal := cell_size * 0.7072
	for key: Vector2i in cells:
		var members: PackedInt32Array = cells[key]
		var center := Vector3(
			-heightfield.width * 0.5 + (float(key.x) + 0.5) * cell_size,
			0.0,
			-heightfield.depth * 0.5 + (float(key.y) + 0.5) * cell_size
		)
		center.y = heightfield.get_height(center.x, center.z)

		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh
		multimesh.instance_count = members.size()
		for slot in members.size():
			var index := members[slot]
			var xform := transforms[index]
			xform.origin -= center
			multimesh.set_instance_transform(slot, xform)
			multimesh.set_instance_color(slot, colors[index])

		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d" % [node_name, key.x, key.y]
		instance.multimesh = multimesh
		instance.material_override = material
		instance.position = center
		instance.visibility_range_end = draw_distance + half_diagonal
		instance.visibility_range_end_margin = 20.0
		instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		instance.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if shadows
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		layer.add_child(instance)


## The tyre-surface query mesh for the grass (from main's tyre effects): one
## small quad per grass clump, just above the ground, on the query-only physics
## layer. It carries no wheel support; the terrain stays the solid collider.
## Built from the clump centres rather than from every tuft (~490k), so the
## shape stays near the size it had with the old dry-grass layer. Quads that
## would reach onto a road are skipped, so the road ribbons keep their surface.
func _add_grass_surface(transforms: Array[Transform3D]) -> void:
	var faces := PackedVector3Array()
	for pose: Transform3D in transforms:
		var half := grass_surface_half_size * pose.basis.x.length()
		var x: float = pose.origin.x
		var z: float = pose.origin.z
		if not _clear_of_roads(x, z, half * 1.42):
			continue
		var a := _grass_corner(x - half, z - half)
		var b := _grass_corner(x + half, z - half)
		var c := _grass_corner(x - half, z + half)
		var d := _grass_corner(x + half, z + half)
		faces.append_array(PackedVector3Array([a, b, c, b, d, c]))
	if faces.is_empty():
		return

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	TireSurface.add_proxy(self, shape, TireSurface.Kind.GRASS)


func _grass_corner(x: float, z: float) -> Vector3:
	return Vector3(x, heightfield.get_surface_height(x, z) + 0.06, z)
