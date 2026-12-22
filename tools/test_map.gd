extends SceneTree
## Camps, points of interest, wrecks and the ground of the desert map.
## Run: godot --headless --path . --fixed-fps 60 -s tools/test_map.gd

## A climb a car manages off the road, as rise over run.
const CAR_GRADE := 0.55

var checks := 0
var failures := 0


func _initialize() -> void:
	run()


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", what)
	else:
		print("PASS: ", what)


func run() -> void:
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 30:
		await physics_frame
	var island := scene.get_node(^"IslandWorld") as IslandWorld
	var field := island.heightfield
	var roads := island._road_index
	var loot := LootService.find(self)
	var player := scene.get_node(^"Player") as Node3D
	var start := island.to_local(player.global_position)
	var reached := _flood(field, start.x, start.z)
	var yards: Array[Node] = get_nodes_in_group(Junkyard.GROUP)

	# --- Camps --------------------------------------------------------------------
	check(field.camps.size() == 8, "eight camps")
	var placement := SitePlacement.new()
	placement.index_scenery(scene)
	var probe := ConstructionSite.new()
	probe.setup(ConstructionSite.Piece.SHOP)
	scene.add_child(probe)
	for camp: Dictionary in field.camps:
		var camp_name: String = camp["name"]
		var at := Vector3(camp["x"], camp["height"], camp["z"])
		var radius: float = camp["radius"]
		# The road's bed may cut into the outermost metres.
		var relief := 0.0
		for ring in 5:
			for step in 16:
				var offset := Vector2.from_angle(TAU * step / 16.0) * radius * (ring + 1) / 6.0
				relief = maxf(relief, absf(field.get_surface_height(at.x + offset.x, at.z + offset.y) - at.y))
		check(relief < 0.2, "%s is flat (%.2f m)" % [camp_name, relief])
		check(_is_reached(field, reached, at.x, at.z), "%s can be reached by car" % camp_name)
		var road := INF
		for step in 32:
			var edge := Vector2.from_angle(TAU * step / 32.0) * radius
			road = minf(road, roads.clearance(at.x + edge.x, at.z + edge.y))
		check(road < 40.0, "%s lies at a road (%.0f m)" % [camp_name, road])
		var built := 0
		for spot: Vector2 in [Vector2.ZERO, Vector2(14, 0), Vector2(-14, 9), Vector2(5, -16)]:
			if placement.terrain(probe, island.to_global(at + Vector3(spot.x, 0, spot.y)), 0.0):
				built += 1
		check(built == 4, "%s can be built on (%d of 4 spots)" % [camp_name, built])
		var clear := true
		for site: Dictionary in field.sites:
			clear = clear and Vector2(site["x"] - at.x, site["z"] - at.z).length() > radius + float(site["radius"]) + 100.0
		check(clear, "%s is clear of points of interest and junkyards" % camp_name)
		var finds := 0
		for spot: Transform3D in loot.spots:
			var local := island.to_local(spot.origin)
			if Vector2(local.x - at.x, local.z - at.z).length() < radius + 20.0:
				finds += 1
		for wreck: Node3D in get_nodes_in_group(AbandonedWreck.GROUP):
			var local := island.to_local(wreck.global_position)
			if Vector2(local.x - at.x, local.z - at.z).length() < radius:
				finds += 1
		check(finds == 0, "%s has no loot" % camp_name)
	probe.queue_free()

	# --- Points of interest ---------------------------------------------------------
	var places: Array[Node] = get_nodes_in_group(IslandPois.GROUP) + get_nodes_in_group(&"salvage_landmarks")
	check(places.size() >= 25, "points of interest (%d)" % places.size())
	var kinds: Dictionary = {}
	for place: Node3D in places:
		var at := island.to_local(place.global_position)
		var spots := 0
		for spot: Transform3D in loot.spots:
			if Vector2(spot.origin.x - place.global_position.x, spot.origin.z - place.global_position.z).length() <= loot.site_max_radius + 0.5:
				spots += 1
		check(spots >= 1, "%s has loot (%d spots)" % [place.name, spots])
		var kind: String = place.get_meta(&"poi_kind", "")
		kinds[kind] = true
		# These two stand at the end of their road, not beside it.
		if not kind in ["sealed_tunnel", "cliff_end"]:
			check(roads.clearance(at.x, at.z) > 3.0, "%s is not on a road" % place.name)
		check(_is_reached(field, reached, at.x, at.z), "%s can be reached by car" % place.name)
		for yard: Node3D in yards:
			if yard.global_position.distance_to(place.global_position) < 200.0:
				check(false, "%s stands in %s" % [place.name, yard.name])
	for kind in ["gas_ruin", "shed_ruin", "sealed_tunnel", "cliff_end", "airstrip", "truck_stop", "solar", "drive_in", "mission"]:
		check(kinds.has(kind), "the map has a %s" % kind)
	var rich := 0
	for spot: Transform3D in loot.spots:
		rich += int(loot.table_at(spot.origin) == loot.rich_table)
	check(rich >= 8 and rich < loot.spots.size() / 2, "the better places roll the rich table (%d of %d)" % [rich, loot.spots.size()])
	for yard: Node3D in yards:
		var at := island.to_local(yard.global_position)
		check(_is_reached(field, reached, at.x, at.z), "%s can be reached by car" % yard.name)

	# --- Ground ---------------------------------------------------------------------
	var space := island.get_world_3d().direct_space_state
	var holes := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 4000:
		var x := rng.randf_range(-0.48, 0.48) * field.width
		var z := rng.randf_range(-0.48, 0.48) * field.depth
		var height := field.get_surface_height(x, z)
		var ray := PhysicsRayQueryParameters3D.create(island.to_global(Vector3(x, height + 400.0, z)), island.to_global(Vector3(x, height - 2.0, z)), 1)
		if space.intersect_ray(ray).is_empty():
			holes += 1
	check(holes == 0, "no holes in the ground (%d of 4000)" % holes)
	for road: Dictionary in field.roads:
		var steepest := 0.0
		var points: PackedVector3Array = road["points"]
		for index in range(1, points.size()):
			var a := points[index - 1]
			var b := points[index]
			var run := Vector2(b.x - a.x, b.z - a.z).length()
			if run > 3.0:
				steepest = maxf(steepest, absf(field.get_surface_height(b.x, b.z) - field.get_surface_height(a.x, a.z)) / run)
		check(steepest < 0.35, "%s has no step or wall (grade %.2f)" % [road["name"], steepest])

	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Every grid point a car can drive to from (x, z).
func _flood(field: IslandHeightfield, x: float, z: float) -> PackedByteArray:
	var stride := field.cols + 1
	var seen := PackedByteArray()
	seen.resize(field.heights.size())
	var queue := PackedInt32Array([_index(field, x, z)])
	seen[queue[0]] = 1
	var head := 0
	while head < queue.size():
		var index := queue[head]
		head += 1
		var i := index % stride
		var j := index / stride
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to := Vector2i(i, j) + step
			if to.x < 0 or to.y < 0 or to.x > field.cols or to.y > field.rows:
				continue
			var next := to.y * stride + to.x
			if seen[next] == 0 and absf(field.heights[next] - field.heights[index]) < CAR_GRADE * field.cell_x:
				seen[next] = 1
				queue.append(next)
	return seen


func _index(field: IslandHeightfield, x: float, z: float) -> int:
	return clampi(roundi((z + field.depth * 0.5) / field.cell_z), 0, field.rows) * (field.cols + 1) \
		+ clampi(roundi((x + field.width * 0.5) / field.cell_x), 0, field.cols)


func _is_reached(field: IslandHeightfield, seen: PackedByteArray, x: float, z: float) -> bool:
	return seen[_index(field, x, z)] == 1
