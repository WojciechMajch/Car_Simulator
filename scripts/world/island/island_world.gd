@tool
class_name IslandWorld
extends Node3D
## The live scene streams terrain generated from the layout. Optional baked
## scenes are static previews and keep the original spawn-anchor contract.

@export_file("*.json") var layout_path: String = "res://data/island_layout.json"
## The baked map. Cleared, the island is generated every time instead.
@export_file("*.tscn") var generated_scene_path: String = ""

@export_group("Grid")
## Sample spacing of the height field, in metres. Divides both axes evenly.
@export var cell_size: float = 12.5
@export var terrain_seed: int = 20261208

@export_group("Detail")
## Side of one terrain mesh and collision chunk, in metres.
@export var chunk_size: float = 500.0
## Distance at which the chunk meshes hand over to the far mesh, in metres.
@export var lod_distance: float = 2600.0
## Sample spacing of the far terrain mesh, in metres.
@export var far_cell_size: float = 50.0
@export var scatter_enabled: bool = true

@export_group("Atmosphere")
## Distant ground near the horizon wavers in the heat (a full-screen pass).
@export var heat_shimmer: bool = true:
	set(value):
		heat_shimmer = value
		if _atmosphere != null:
			_atmosphere.set_heat_shimmer(value)
## Dust motes and faint sand clouds drifting with the wind around the camera.
@export var dust_particles: bool = true:
	set(value):
		dust_particles = value
		if _atmosphere != null:
			_atmosphere.set_dust(value)

@export_group("Generation")
## Build the island while the scene is open in the editor. Turn off to open the
## scene quickly and generate only when the game runs.
@export var build_in_editor: bool = true

@export_group("Spawns")
## The car, placed on the highway at load.
@export var vehicle: Node3D
## The player, placed on the shoulder beside the car.
@export var player: Node3D
## Other cars parked in the scene at fixed spots. Their height is set to the
## ground under them at load, so a change to the terrain can never leave one
## buried in the road or dropping onto it.
@export var parked_vehicles: Array[Node3D] = []
## How far above the ground a parked car is released, in metres.
@export var parked_drop: float = 0.12
## Fraction along the highway from the junkyard gate.
@export_range(0.0, 1.0) var spawn_along_highway: float = 0.0

@export_group("Abandoned Wrecks")
## Wrecks along the roads and in the open; each point of interest adds one more.
@export_range(0, 100, 1) var wreck_count: int = 66
@export_range(0, 100, 0.5) var paved_wreck_weight: float = 40
@export_range(0, 100, 0.5) var dirt_wreck_weight: float = 30
@export_range(0, 100, 0.5) var sand_wreck_weight: float = 30
@export var wreck_model_variations: Array[PackedScene] = [
	preload("res://scenes/salvage/wreck_saloon.tscn"),
	preload("res://scenes/salvage/wreck_utility.tscn"),
	preload("res://scenes/salvage/wreck_coupe.tscn"),
]

@export_group("Salvage")
@export var scrap_spawns: ScrapSpawnManager

@export_group("Junkyards")
## Each is placed on the layout site named by its `site_name`, its floor level
## with the flattened pad and its gate facing the road.
@export var junkyards: Array[Junkyard] = []

## The height field every other system reads.
var heightfield: IslandHeightfield
var layout: IslandLayout

## Set by `tools/build_island_map.gd` before `build()`: the bake needs the runtime
## map, with its distance culling and far mesh, not the lighter editor preview.
var baking: bool = false

var _built: bool = false
var _road_index: IslandRoadIndex
var _props: IslandProps
var _atmosphere: IslandAtmosphere
var _landmarks: IslandLandmarks
var _pois: IslandPois
var _highway: IslandHighway


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	build()


## Loads or builds the whole island once. Safe to call from other scripts.
func build() -> void:
	if _built:
		return
	_built = true

	var started := Time.get_ticks_msec()
	if _load_generated_scene():
		print("[IslandWorld] loaded %s in %d ms" % [
			generated_scene_path.get_file(),
			Time.get_ticks_msec() - started,
		])
	else:
		_generate()

	if not Engine.is_editor_hint() and not baking:
		if heightfield == null and (scrap_spawns != null or not junkyards.is_empty()):
			_prepare_heightfield()
		_place_junkyards()
		_place_spawns()
		if scrap_spawns != null and heightfield != null:
			scrap_spawns.start(heightfield)
		var idle := IdleVehicles.new()
		idle.name = "IdleVehicles"
		add_child(idle)


## Instantiates the baked map when there is one.
func _load_generated_scene() -> bool:
	if generated_scene_path.is_empty():
		return false
	if not ResourceLoader.exists(generated_scene_path):
		return false

	var packed := load(generated_scene_path) as PackedScene
	if packed == null:
		push_error("IslandWorld: %s is not a scene." % generated_scene_path)
		return false

	var map := packed.instantiate()
	if map == null:
		return false

	map.name = "IslandMap"
	add_child(map)

	if Engine.is_editor_hint():
		_show_unculled(map)

	return true


## Makes the baked map behave like the generated preview while it is open in the
## editor. Its meshes carry the visibility ranges the game uses, and the editor
## camera is culled by them too, so looking at the whole island from above would
## hide the terrain outside `lod_distance` and draw the coarse far tiles instead.
## Here the far tiles are hidden and the chunks are shown at every distance, so
## the perimeter range is in the viewport wherever the camera goes. This changes
## nothing that is saved: the bake keeps its LOD.
func _show_unculled(map: Node) -> void:
	for node in map.find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		if geometry == null:
			continue
		if geometry.name.begins_with("TerrainFar_"):
			geometry.visible = false
		else:
			geometry.visibility_range_end = 0.0


## Runs the procedural generator. This is the fallback, and the path the bake tool
## drives when it writes the map out.
func _generate() -> void:
	var started := Time.get_ticks_msec()

	if not _prepare_heightfield():
		return

	_build_terrain()
	_build_backdrop()
	_build_roads()
	_build_highway()
	_build_camps()
	_road_index = IslandRoadIndex.new()
	_road_index.build(heightfield)
	_build_landmarks()
	_build_pois()
	_build_spawn_anchor()
	_build_props()
	if scatter_enabled:
		_build_scatter()
	_build_details()
	_build_atmosphere()
	_build_clouds()

	_build_bounds()
	if not Engine.is_editor_hint() and not baking:
		var terrain := get_node("Terrain") as IslandTerrain
		terrain.register_details(self)

	var elapsed := Time.get_ticks_msec() - started
	print("[IslandWorld] %s built in %d ms (%d x %d samples, %d roads)" % [
		layout_path.get_file(),
		elapsed,
		heightfield.cols + 1,
		heightfield.rows + 1,
		heightfield.roads.size(),
	])


func _prepare_heightfield() -> bool:
	layout = IslandLayout.load_from_file(layout_path)
	if layout == null:
		push_error("IslandWorld: could not load %s" % layout_path)
		return false

	heightfield = IslandHeightfield.new()
	heightfield.configure(
		layout,
		layout.width,
		layout.depth,
		cell_size,
		terrain_seed
	)
	heightfield.build()

	return true


func _build_terrain() -> void:
	var terrain := IslandTerrain.new()
	terrain.name = "Terrain"
	terrain.chunk_size = chunk_size
	terrain.lod_distance = lod_distance
	terrain.far_cell_size = far_cell_size
	add_child(terrain)
	# Preview and baked scenes have no runtime streamer.
	terrain.build(heightfield, Engine.is_editor_hint() or baking)


## The ranges beyond the map, so the skyline over the perimeter is more desert
## rather than the cut edge of the terrain mesh.
func _build_backdrop() -> void:
	var backdrop := IslandBackdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	backdrop.build(heightfield)


func _build_roads() -> void:
	var roads := IslandRoads.new()
	roads.name = "Roads"
	add_child(roads)
	roads.build(heightfield)


func _build_highway() -> void:
	_highway = IslandHighway.new()
	_highway.name = "Highway"
	_highway.paved_runs = (get_node(^"Roads") as IslandRoads).paved_runs
	add_child(_highway)
	_highway.build(heightfield)


func _build_camps() -> void:
	var camps := IslandCamps.new()
	camps.name = "Camps"
	add_child(camps)
	camps.build(heightfield)


func _build_scatter() -> void:
	var scatter := IslandScatter.new()
	scatter.name = "Scatter"
	if _landmarks != null:
		scatter.exclusions = _landmarks.exclusions
	if _props != null:
		scatter.clear_spots = _props.footprints
	scatter.road_index = _road_index
	add_child(scatter)
	scatter.build(heightfield)


## Drifting low-poly clouds over the island.
func _build_clouds() -> void:
	var clouds := IslandClouds.new()
	clouds.name = "Clouds"
	add_child(clouds)
	clouds.build(terrain_seed)


## Heat shimmer and blowing dust; only in the running game, not in the editor.
func _build_atmosphere() -> void:
	if Engine.is_editor_hint() or baking:
		return
	_atmosphere = IslandAtmosphere.new()
	_atmosphere.name = "Atmosphere"
	add_child(_atmosphere)
	_atmosphere.build(heightfield, heat_shimmer, dust_particles)


## Power line, wrecks, pumpjacks, drums, fences and bones.
func _build_props() -> void:
	_props = IslandProps.new()
	_props.name = "Props"
	_props.wreck_count = wreck_count
	_props.wreck_weights = Vector3(paved_wreck_weight, dirt_wreck_weight, sand_wreck_weight)
	_props.wreck_variations = wreck_model_variations
	if _highway != null:
		_props.wreck_exclusions.assign(_highway.prop_exclusions)
	var anchor := get_node_or_null(^"SpawnAnchor") as Marker3D
	if anchor != null:
		_props.wreck_exclusions.append(Vector3(anchor.position.x, anchor.position.z, 25.0))
	for parked: Node3D in parked_vehicles:
		if parked != null:
			var spot: Vector3 = to_local(parked.global_position)
			_props.wreck_exclusions.append(Vector3(spot.x, spot.z, 6.0))
	if _landmarks != null:
		_props.exclusions = _landmarks.exclusions
	if _pois != null:
		_props.exclusions.append_array(_pois.exclusions)
	add_child(_props)
	_props.build(heightfield, _road_index)


## Diner, motel, quarry, mine, radio relay, checkpoint and oil field on the
## layout's POI sites.
func _build_pois() -> void:
	_pois = IslandPois.new()
	_pois.name = "PointsOfInterest"
	add_child(_pois)
	_pois.build(heightfield, wreck_model_variations)


## The rock arch, water tower and lighthouse.
func _build_landmarks() -> void:
	_landmarks = IslandLandmarks.new()
	_landmarks.name = "Landmarks"
	add_child(_landmarks)
	_landmarks.build(heightfield, _road_index)


## Tyre marks, dust and reflector posts along the roads.
func _build_details() -> void:
	var details := IslandDetails.new()
	details.name = "RoadDetails"
	add_child(details)
	details.build(heightfield, _road_index)


## Invisible walls on the edges of the world, behind and above the
## perimeter range. The rock is the barrier the player actually meets; these only
## catch something that somehow got over a crest, so a vehicle cannot leave the
## map entirely.
func _build_bounds() -> void:
	var half_width := layout.width * 0.5
	var half_depth := layout.depth * 0.5
	var bottom := -400.0
	var top := 10000.0
	var height := top - bottom
	var center_y := (top + bottom) * 0.5

	var walls := [
		{"size": Vector3(layout.width, height, 4.0), "at": Vector3(0.0, center_y, -half_depth)},
		{"size": Vector3(layout.width, height, 4.0), "at": Vector3(0.0, center_y, half_depth)},
		{"size": Vector3(4.0, height, layout.depth), "at": Vector3(-half_width, center_y, 0.0)},
		{"size": Vector3(4.0, height, layout.depth), "at": Vector3(half_width, center_y, 0.0)},
	]

	var bounds := Node3D.new()
	bounds.name = "Bounds"
	add_child(bounds)

	for wall: Dictionary in walls:
		var body := StaticBody3D.new()
		body.position = wall["at"]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall["size"]
		shape.shape = box
		body.add_child(shape)
		bounds.add_child(body)


## Places the car and the player at the spawn anchor, which is part of the
## generated map. Reading it from the map rather than from the height field keeps
## the spawn working when the island is loaded from a baked scene.
func _place_spawns() -> void:
	var anchor := find_child("SpawnAnchor", true, false) as Marker3D
	if anchor == null:
		return

	if vehicle != null:
		# The car's collision box hangs about 2 m above its origin, so drop the
		# origin that far into the road to let it settle onto the surface.
		vehicle.global_position = anchor.global_position - Vector3.UP * 1.9
		vehicle.global_rotation = Vector3(0.0, anchor.global_rotation.y, 0.0)

	if player != null:
		player.global_position = (
			anchor.global_position + anchor.global_basis.x * 7.0 + Vector3.UP * 0.2
		)

	if heightfield == null:
		return
	var yard := heightfield.find_site("Route 9 Auto Wreckers")
	if not yard.is_empty():
		_starter_workshop(yard)
		if player != null:
			player.global_position = to_global(Vector3(yard.x + 39, yard.height + 0.2, yard.z))
			if player is PlayerController and player.camera is PlayerCamera:
				player.camera.prepare_exit(Vector3.LEFT)
	_settle_parked_vehicles(yard)


# Development bay belongs to the world, so construction saves never duplicate it.
func _starter_workshop(yard: Dictionary) -> void:
	var shop := ConstructionSite.new()
	shop.name = "StarterWorkshop"
	shop.setup(ConstructionSite.Piece.SHOP)
	shop.paid = ConstructionSite.COST[shop.kind]
	shop.position = Vector3(yard.x + 47, yard.height, yard.z - 23)
	add_child(shop)
	shop.reserve()
	(shop.model as MeshInstance3D).material_override = IslandMaterials.prop(Color.WHITE, 0.9)
	var trim := IslandMeshes.begin()
	JunkyardMeshes.box(trim, Vector3(0, 4.52, 5.38), Vector3(8.35, 0.76, 0.26), IslandPois.RED)
	for x in [-3.6, 3.6]:
		JunkyardMeshes.box(trim, Vector3(x, 4.52, 5.53), Vector3(0.65, 0.18, 0.1), IslandPois.CREAM)
	var fascia := MeshInstance3D.new()
	fascia.mesh = trim.commit()
	fascia.material_override = SalvageMeshes.material()
	shop.add_child(fascia)
	var sign := Label3D.new()
	sign.text = "ROUTE 9   /   WORKSHOP"
	sign.font_size = 60
	sign.pixel_size = 0.007
	sign.position = Vector3(0, 4.5, 5.53)
	sign.visibility_range_end = 180.0
	shop.add_child(sign)


func _place_junkyards() -> void:
	if heightfield == null:
		return
	for yard: Junkyard in junkyards:
		if yard != null:
			_place_junkyard(yard)


## Puts a junkyard on its flattened site, gate towards the road. The floor is
## lifted to the highest ground inside the walls so no terrain shows through.
func _place_junkyard(junkyard: Junkyard) -> void:
	var site: Dictionary = heightfield.find_site(junkyard.site_name)
	if site.is_empty():
		push_warning("IslandWorld: no '%s' site in the layout." % junkyard.site_name)
		return
	var x: float = site["x"]
	var z: float = site["z"]
	var yaw: float = deg_to_rad(float(site["rotation"]))
	var ground: float = float(site["height"])
	var turn := Basis(Vector3.UP, yaw)
	for i in 9:
		for j in 11:
			# Inside the walls only: road blending can lift the ground under a wall
			# corner a little, which the wall hides; the floor must not follow it.
			var local := Vector3(lerpf(-31.0, 31.0, i / 8.0), 0.0, lerpf(-43.0, 43.0, j / 10.0))
			var at: Vector3 = turn * local
			ground = maxf(ground, heightfield.get_surface_height(x + at.x, z + at.z))
	var origin: Vector3 = to_global(Vector3(x, ground + 0.02 - junkyard.floor_height, z))
	junkyard.global_transform = Transform3D(turn, origin)


## Drops each parked car onto the highest ground under its footprint. Their
## origins sit at the bottom of the wheels, so this is the ground height plus a
## small drop for the suspension to settle.
func _settle_parked_vehicles(yard: Dictionary) -> void:
	if heightfield == null:
		return
	for parked in parked_vehicles:
		if parked == null:
			continue
		var at := parked.global_position
		if not yard.is_empty():
			at.x = yard.x + 48
			at.z = yard.z + 14 + parked_vehicles.find(parked) * 7
		var ground := -INF
		for offset: Vector2 in [
			Vector2.ZERO, Vector2(2.5, 0.0), Vector2(-2.5, 0.0), Vector2(0.0, 2.5), Vector2(0.0, -2.5),
		]:
			ground = maxf(ground, heightfield.get_surface_height(at.x + offset.x, at.z + offset.y))
		parked.global_position = Vector3(at.x, ground + parked_drop, at.z)


## Marks where the car starts, on the highway, facing down the road.
func _build_spawn_anchor() -> void:
	var points := _highway_points()
	if points.is_empty():
		return

	var index := clampi(
		int(round(spawn_along_highway * float(points.size() - 1))),
		0,
		points.size() - 1
	)
	var point := points[index]
	var direction := _highway_direction(points, index)

	var anchor := Marker3D.new()
	anchor.name = "SpawnAnchor"
	anchor.position = point
	# The car's forward axis is -Z, so this faces it down the road.
	anchor.rotation = Vector3(0.0, atan2(-direction.x, -direction.z), 0.0)
	add_child(anchor)


func _highway_points() -> PackedVector3Array:
	if heightfield == null:
		return PackedVector3Array()

	for road: Dictionary in heightfield.roads:
		if road["paved"]:
			return road["points"]

	return PackedVector3Array()


func _highway_direction(points: PackedVector3Array, index: int) -> Vector3:
	var a := points[maxi(index - 2, 0)]
	var b := points[mini(index + 2, points.size() - 1)]
	var direction := b - a
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return Vector3.RIGHT

	return direction.normalized()
