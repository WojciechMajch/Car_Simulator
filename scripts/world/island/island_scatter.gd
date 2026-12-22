class_name IslandScatter
extends Node3D
## Instances the island's dry desert cover and loose rock: clusters of dry grass,
## thorn bushes, cacti (saguaros, barrel cacti, prickly pears), dead trees,
## Joshua trees, dead wood, tumbleweeds rolling in the wind, angular rocks and
## the larger boulders around the mountain feet. Nothing on the island is green:
## the zones only change how dense and how warm the cover is.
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
const TUMBLEWEED_MATERIAL := "res://resources/materials/tumbleweed.tres"

@export var scatter_seed: int = 4242
## Vegetation keeps this far from the foot of the perimeter range, in metres.
@export var rim_clearance: float = 40.0
## Side of one scatter cell, in metres.
@export var cell_size: float = 400.0

@export_group("Counts")
@export var thorn_bush_count: int = 2600
@export var small_thorn_count: int = 2400
## Dry grass grows only in clusters: `grass_count` cluster centres, each with
## `grass_clump_size` more tufts within `grass_clump_radius`.
@export var grass_count: int = 5500
@export var grass_clump_size: int = 10
@export var grass_clump_radius: float = 3.0
## Half the side of the grass tyre-surface quad around each clump centre, in
## metres at scale 1 (the clumps spread 3 m; the dense core is reported).
@export var grass_surface_half_size: float = 1.6
@export var saguaro_count: int = 700
@export var barrel_cactus_count: int = 900
@export var prickly_pear_count: int = 700
@export var dead_tree_count: int = 230
@export var joshua_tree_count: int = 600
@export var rock_count: int = 3200
@export var boulder_count: int = 520
@export var stump_count: int = 260
@export var log_count: int = 200
@export var tumbleweed_count: int = 140

## Cover rocks: a cluster every `cover_spacing` metres along each road (on a
## random side, at `cover_offset` metres beyond the road edge), a ring of
## clusters around each camp and a few at each landmark.
@export var cover_spacing: float = 130.0
@export var cover_offset: Vector2 = Vector2(6.0, 11.0)
@export var cover_per_camp: int = 6
@export var cover_per_landmark: int = 2

## Share of every layer that grows within `roadside_reach` metres of a road,
## where it is seen. The rest is spread over the whole basin.
@export_range(0.0, 1.0, 0.05) var roadside_share: float = 0.7
@export var roadside_reach: float = 160.0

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
@export var tumbleweed_distance: float = 300.0
@export var cover_distance: float = 900.0

@export_group("Look")
## Zone tints, as `(desert, steppe, forest, coast)` sRGB colours: golds,
## beiges and light browns only.
@export var grass_tints: PackedColorArray = PackedColorArray([
	Color(0.96, 0.84, 0.58), Color(0.94, 0.82, 0.52), Color(0.86, 0.72, 0.5), Color(0.98, 0.9, 0.7),
])
## Multiplied over the thorn bushes' own grey-brown colours.
@export var bush_tints: PackedColorArray = PackedColorArray([
	Color(1.04, 0.94, 0.84), Color(1.0, 0.92, 0.8), Color(0.92, 0.84, 0.76), Color(1.04, 0.98, 0.9),
])
@export var rock_tints: PackedColorArray = PackedColorArray([
	Color(0.86, 0.6, 0.48), Color(0.78, 0.74, 0.68), Color(0.66, 0.68, 0.66), Color(0.9, 0.86, 0.78),
])

## Footprints to keep clear, as `Vector3(x, z, radius)` (the landmarks). The
## boulders ignore them, so their placement and collision never change.
var exclusions: Array[Vector3] = []
## Spots occupied by props such as wrecks and fuel tanks.
var clear_spots: Array[Vector3] = []
## Exact road edges; the grid road mask alone can miss a road's edge by a metre.
var road_index: IslandRoadIndex

const ZONE_CELL := 60.0
var _zone_grid: Dictionary[Vector2i, Array] = {}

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
	_index_zones()

	_build_bushes()
	_build_grass()
	_build_cacti()
	_build_trees()
	_build_rocks()
	_build_boulders()
	_build_deadwood()
	_build_tumbleweeds()
	_build_cover()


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
	var placed := _place(thorn_bush_count, 0.34, Vector2(0.8, 1.6), 11, 0.18, -0.03)
	_tint_by_zone(placed, bush_tints)
	_jitter(placed, 0.08)
	_emit("ThornBushes", IslandMeshes.thorn_bush(11), placed, _foliage_material, bush_distance, true)

	var small := _place(small_thorn_count, 0.3, Vector2(0.45, 0.8), 23, 0.1, -0.02)
	_tint_by_zone(small, bush_tints)
	_jitter(small, 0.08)
	_emit("SmallThorns", IslandMeshes.thorn_bush(23), small, _foliage_material, shrub_distance, false)


## Dry grass, only in sparse clusters: a cluster centre is placed like any
## other plant, then the cluster grows around it. The cluster centres are also
## where the tyre-surface query reports grass.
func _build_grass() -> void:
	var placed := _place(
		grass_count, 0.3, Vector2(0.9, 1.6), 51, 0.2, 0.0,
		Vector4(0.45, 0.8, 0.8, 0.5), 10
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


## Cacti of every size: tall saguaros mostly in the open desert, barrel cacti
## and prickly pears everywhere. They stand still in the wind.
func _build_cacti() -> void:
	var saguaros := _place(saguaro_count, 0.14, Vector2(0.6, 1.8), 37, 0.0, -0.05,
		Vector4(1.0, 0.5, 0.35, 0.3), 14, 3.0)
	_shade(saguaros, 0.88, 1.08)
	_jitter(saguaros, 0.05)
	_emit("Saguaros", IslandMeshes.cactus(37), saguaros, _vegetation_material, tree_distance, true)

	var barrels := _place(barrel_cactus_count, 0.2, Vector2(0.6, 1.5), 39, 0.05, -0.03,
		Vector4(1.0, 0.7, 0.5, 0.5), 12, 2.0)
	_shade(barrels, 0.88, 1.08)
	_jitter(barrels, 0.05)
	_emit("BarrelCacti", IslandMeshes.barrel_cactus(39), barrels, _vegetation_material, bush_distance, true)

	var pears := _place(prickly_pear_count, 0.2, Vector2(0.7, 1.4), 40, 0.05, -0.03,
		Vector4(0.8, 0.9, 0.6, 0.6), 12, 2.0)
	_shade(pears, 0.88, 1.08)
	_jitter(pears, 0.05)
	_emit("PricklyPears", IslandMeshes.prickly_pear(40), pears, _vegetation_material, bush_distance, true)


## Dead, bleached trees (more on the old steppe and in the former forest) and
## Joshua trees (on the open desert and the steppe).
func _build_trees() -> void:
	var dead := _place(dead_tree_count, 0.16, Vector2(0.8, 1.5), 41, 0.15, -0.08,
		Vector4(0.2, 0.7, 1.0, 0.3), 10, 6.0)
	_shade(dead, 0.88, 1.1)
	_jitter(dead, 0.05)
	_grow_clumps(dead, 2, 8.0, 417)
	_emit("DeadTrees", IslandMeshes.dead_tree(41), dead, _foliage_material, tree_distance, true)

	var joshua := _place(joshua_tree_count, 0.16, Vector2(0.8, 1.5), 43, 0.1, -0.08,
		Vector4(1.0, 0.8, 0.3, 0.1), 10, 6.0)
	_shade(joshua, 0.88, 1.1)
	_jitter(joshua, 0.05)
	# Half of them umbrella acacias (docs/ART_STYLE.md: desert trees, no pines).
	var trees := _split(joshua, 2)
	_emit("JoshuaTrees", IslandMeshes.joshua_tree(43), trees[0], _foliage_material, tree_distance, true)
	_emit("Acacias", IslandMeshes.acacia(44), trees[1], _foliage_material, tree_distance, true)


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


## Bleached stumps and fallen logs, mostly where the dead trees stand.
func _build_deadwood() -> void:
	var stumps := _place(stump_count, 0.2, Vector2(0.8, 1.3), 71, 0.05, -0.02,
		Vector4(0.15, 0.6, 1.0, 0.2), 20, 4.0)
	_shade(stumps, 0.85, 1.1)
	_emit("Stumps", IslandMeshes.stump(71), stumps, _vegetation_material, deadwood_distance, true)

	var logs := _place(log_count, 0.16, Vector2(0.8, 1.2), 73, 0.05, -0.05,
		Vector4(0.15, 0.6, 1.0, 0.2), 20, 5.0)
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


## Large rocks, chest to head high, as cover for gunfights: in small clusters
## beside the roads, around the camps and at the landmarks. Never on a road or
## inside a camp. Collision is the drawn rock triangles, like the boulders. A
## separate random generator keeps every other layer where it was.
func _build_cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed + 7777
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var placed := {"transforms": transforms, "colors": colors}

	for road: Dictionary in heightfield.roads:
		var points: PackedVector3Array = road["points"]
		var half := float(road["width"]) * 0.5
		var travelled := rng.randf_range(0.0, cover_spacing)
		for index in range(points.size() - 1):
			var a := points[index]
			var b := points[index + 1]
			var flat := Vector2(b.x - a.x, b.z - a.z)
			var length := flat.length()
			if length < 0.05:
				continue
			travelled += length
			if travelled < cover_spacing:
				continue
			travelled = rng.randf_range(-0.25, 0.25) * cover_spacing
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var lateral := Vector2(-flat.y, flat.x) / length * side
			var at := Vector2(b.x, b.z) + lateral * (half + rng.randf_range(cover_offset.x, cover_offset.y))
			_cover_cluster(rng, at, placed)

	for camp: Dictionary in heightfield.camps:
		var radius: float = camp["radius"]
		for index in cover_per_camp:
			var angle := TAU * (float(index) + rng.randf_range(-0.3, 0.3)) / float(cover_per_camp)
			var reach := radius + heightfield.camp_blend * 0.6 + rng.randf_range(4.0, 12.0)
			_cover_cluster(rng, Vector2(float(camp["x"]), float(camp["z"])) + Vector2(cos(angle), sin(angle)) * reach, placed)

	for zone: Vector3 in exclusions:
		for index in cover_per_landmark:
			var angle := rng.randf_range(0.0, TAU)
			_cover_cluster(rng, Vector2(zone.x, zone.y) + Vector2(cos(angle), sin(angle)) * (zone.z + rng.randf_range(3.0, 8.0)), placed)

	_tint_by_zone(placed, rock_tints)
	var mesh := IslandMeshes.rock(97, Vector3(1.5, 1.25, 1.3), 0.2, 1.0)
	_emit("CoverRocks", mesh, placed, _vegetation_material, cover_distance, true, true)
	var triangles := IslandCollision.instance_triangles(mesh, transforms)
	IslandCollision.add_trimesh(self, "CoverRocksCollision", triangles)
	print("[IslandScatter] %d cover rocks" % transforms.size())


## Two or three cover rocks around `at`, each checked on its own.
func _cover_cluster(rng: RandomNumberGenerator, at: Vector2, placed: Dictionary) -> void:
	var transforms: Array[Transform3D] = placed["transforms"]
	var colors: Array[Color] = placed["colors"]
	var count := rng.randi_range(2, 3)
	for index in count:
		var x := at.x + rng.randf_range(-3.0, 3.0)
		var z := at.y + rng.randf_range(-3.0, 3.0)
		var scale_value := rng.randf_range(0.9, 1.3)
		var yaw := rng.randf_range(0.0, TAU)
		if heightfield.basin_distance(x, z) < 20.0 or heightfield.is_in_camp(x, z):
			continue
		if not _clear_of_roads(x, z, 3.5) or _excluded(Vector3(x, 0.0, z)):
			continue
		if 1.0 - heightfield.get_normal(x, z).y > 0.35:
			continue
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(scale_value, scale_value * rng.randf_range(0.85, 1.1), scale_value))
		transforms.append(Transform3D(basis, Vector3(x, heightfield.get_surface_height(x, z) + 0.85 * scale_value, z)))
		colors.append(Color(1.0, 1.0, 1.0) * rng.randf_range(0.9, 1.08))


## Tumbleweeds on open, level ground. Each stands in the middle of the
## stretch it rolls along (see `tumbleweed.gdshader`), so the whole stretch,
## along the wind, must be level, off the roads, dry and clear of landmarks.
## Purely visual: no collision, nothing for a car to hit.
func _build_tumbleweeds() -> void:
	var material := IslandMaterials.load_or(TUMBLEWEED_MATERIAL, _vegetation_material)
	var wind := Vector2(0.8, 0.6)
	var path := 26.0
	if material is ShaderMaterial:
		var shader_wind: Variant = (material as ShaderMaterial).get_shader_parameter("wind_direction")
		if shader_wind is Vector2:
			wind = shader_wind
		var shader_path: Variant = (material as ShaderMaterial).get_shader_parameter("path_length")
		if shader_path is float:
			path = shader_path
	wind = wind.normalized()

	var candidates := _place(tumbleweed_count * 4, 0.06, Vector2(0.9, 1.5), 91, 0.0, 0.0,
		Vector4(1.0, 0.8, 0.6, 0.5), 20, 4.0)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var source: Array[Transform3D] = candidates["transforms"]
	for pose: Transform3D in source:
		if transforms.size() >= tumbleweed_count:
			break
		if not _level_stretch(pose.origin, wind, path):
			continue
		# Upright and evenly scaled: the shader spins the ball itself.
		var scale_value := pose.basis.get_scale().x
		transforms.append(Transform3D(
			Basis(Vector3.UP, _tint_rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale_value),
			pose.origin
		))
		colors.append(Color(1.0, 1.0, 1.0))
	var placed := {"transforms": transforms, "colors": colors}
	_jitter(placed, 0.08)
	_emit("Tumbleweeds", IslandMeshes.tumbleweed(91), placed, material, tumbleweed_distance, true)

	# The balls roll up to half a stretch away from their instance origin;
	# widen each cell's bounds so a cell is not culled while one is still in view.
	var layer := get_node_or_null("Tumbleweeds")
	if layer != null:
		var reach := path * 0.5 + 2.0
		for child in layer.get_children():
			var cell := child as MultiMeshInstance3D
			if cell != null:
				var box := cell.multimesh.get_aabb().grow(reach)
				cell.custom_aabb = box


## True when the ground along `length` metres of `direction`, centred on
## `origin`, stays within half a metre of it and off every road and camp. The
## dry lake pans are fine: tumbleweeds roll across the salt.
func _level_stretch(origin: Vector3, direction: Vector2, length: float) -> bool:
	var steps := 9
	for index in steps:
		var t := (float(index) / float(steps - 1) - 0.5) * length
		var x := origin.x + direction.x * t
		var z := origin.z + direction.y * t
		if not _clear_of_roads(x, z, 2.5) or heightfield.is_in_camp(x, z):
			return false
		if _excluded(Vector3(x, 0.0, z)):
			return false
		if absf(heightfield.get_surface_height(x, z) - origin.y) > 0.5:
			return false
	return true


## Random colour variation per instance: brightness and a slight warm/cool
## drift, `amount` at most. Green never rises above red, so nothing turns green.
func _jitter(placed: Dictionary, amount: float) -> void:
	var colors: Array[Color] = placed["colors"]
	for index in colors.size():
		var c := colors[index]
		var warm := _tint_rng.randf_range(-amount, amount)
		var green := _tint_rng.randf_range(-amount, 0.0) * 0.8
		var light := 1.0 + _tint_rng.randf_range(-amount, amount) * 0.6
		colors[index] = Color(
			c.r * light * (1.0 + warm),
			c.g * light * (1.0 + green),
			c.b * light * (1.0 - warm)
		)


## Rejection-samples `count` instances of one layer over the island and returns
## `{"transforms": Array[Transform3D], "colors": Array[Color]}`.
##
## Without `zone_density` (all zero) no zone thins the layer out.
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
		if zone_rng.randf() < roadside_share:
			var spot := _roadside(zone_rng)
			x = spot.x
			z = spot.y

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

		var height := heightfield.get_surface_height(x, z)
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


## A random point within `roadside_reach` metres of a road, denser towards it.
func _roadside(rng: RandomNumberGenerator) -> Vector2:
	if rng.randf() < 0.2:
		# Around the sites, just outside their pads.
		var places := heightfield.sites + heightfield.camps
		var place: Dictionary = places[rng.randi() % places.size()]
		return Vector2(place["x"], place["z"]) + Vector2.from_angle(rng.randf_range(0.0, TAU)) * (float(place["radius"]) + 8.0 + roadside_reach * rng.randf())
	var road: Dictionary = heightfield.roads[rng.randi() % heightfield.roads.size()]
	if rng.randf() < 0.5:
		road = heightfield.roads[0]
	var points: PackedVector3Array = road["points"]
	var at := points[rng.randi() % points.size()]
	var reach := float(road["width"]) * 0.5 + 3.0 + roadside_reach * pow(rng.randf(), 1.5)
	return Vector2(at.x, at.z) + Vector2.from_angle(rng.randf_range(0.0, TAU)) * reach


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
			if heightfield.playa_weight(x, z) > 0.3:
				continue
			var scale_value := rng.randf_range(0.6, 1.25)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
				Vector3(scale_value, scale_value * rng.randf_range(0.8, 1.3), scale_value)
			)
			transforms.append(Transform3D(basis, Vector3(x, heightfield.get_surface_height(x, z), z)))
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
	for zone: Vector3 in _zone_grid.get(Vector2i(floori(origin.x / ZONE_CELL), floori(origin.z / ZONE_CELL)), []):
		if Vector2(origin.x - zone.x, origin.z - zone.y).length_squared() < zone.z * zone.z:
			return true
	return false


## Files every footprint under the grid cells it touches, so a plant only looks
## at the few beside it.
func _index_zones() -> void:
	_zone_grid.clear()
	for zones: Array[Vector3] in [exclusions, clear_spots]:
		for zone: Vector3 in zones:
			for j in range(floori((zone.y - zone.z) / ZONE_CELL), floori((zone.y + zone.z) / ZONE_CELL) + 1):
				for i in range(floori((zone.x - zone.z) / ZONE_CELL), floori((zone.x + zone.z) / ZONE_CELL) + 1):
					_zone_grid.get_or_add(Vector2i(i, j), []).append(zone)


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
		if not ignore_exclusions and heightfield.playa_weight(origin.x, origin.z) > 0.3:
			continue
		if not ignore_exclusions and road_index != null and road_index.clearance(origin.x, origin.z) < 1.0:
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
