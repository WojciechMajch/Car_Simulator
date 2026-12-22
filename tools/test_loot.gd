extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_loot.gd
##
## Loot: searching an abandoned wreck with a held F gives scrap and maybe
## parts, a second search finds it empty until the respawn time is up, parts
## keep their condition, a full inventory takes nothing; part pickups lie at
## points of interest (seeded, off roads, away from junkyards) and come back
## after being taken; rare parts are rarer. Single player only.

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("run")


func frames(count: int) -> void:
	for i: int in count:
		await physics_frame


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
	await frames(30)
	var loot := LootService.find(self)
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	var player := scene.get_node(^"Player") as PlayerController
	var camera := scene.get_node(^"PlayerCamera") as PlayerCamera
	var inventory: PlayerInventory = (camera.get_node(^"Equipment") as PlayerEquipment).inventory
	var me: int = interaction.get_peer_id()
	check(loot != null and loot.wreck_table != null and loot.poi_table != null, "one loot service with its tables")

	# --- Weights ------------------------------------------------------------------
	var tally: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 4000:
		var entry: LootEntry = loot.poi_table.pick(rng)
		tally[entry.item.item_name] = int(tally.get(entry.item.item_name, 0)) + 1
	check(tally.get("Spark Plug", 0) > 3 * tally.get("Piston", 0) and tally.get("Oil Filter", 0) > 2 * tally.get("Fuel Injector", 0),
		"common parts drop far more often than rare ones (%s)" % tally)
	var a := RandomNumberGenerator.new()
	a.seed = 9
	var b := RandomNumberGenerator.new()
	b.seed = 9
	check(str(loot.wreck_table.roll(a)) == str(loot.wreck_table.roll(b)),
		"same seed, same loot")

	# --- Searching a wreck with a held F ------------------------------------------
	var wrecks: Array[Node] = get_nodes_in_group(AbandonedWreck.GROUP)
	check(wrecks.size() > 10, "wrecks in the world (%d)" % wrecks.size())
	var every_wreck: bool = true
	for wreck: Node in wrecks:
		every_wreck = every_wreck and loot.targets.get(wreck) is WreckSearchTarget
	check(every_wreck, "every wreck is searchable")
	var wreck := wrecks[0] as Node3D
	var target := loot.targets[wreck] as WreckSearchTarget
	player.set_physics_process(false)
	camera.set_process(false)
	var centre: Vector3 = target.global_transform * (target.get_child(0) as CollisionShape3D).position
	var side: Vector3 = wreck.global_basis.x
	var half: float = ((target.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.x * 0.5
	player.global_position = centre + side * (half + 1.2) + Vector3.DOWN * 0.4
	camera.global_position = centre + side * (half + 1.2) + Vector3.UP * 0.4
	camera.look_at(centre)
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Hold F to search wreck"), "aiming at a wreck offers a search (%s)" % interaction.prompt_label.text)
	var scrap: ItemDefinition = loot.wreck_table.scrap_item
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == scrap:
			inventory.put(slot, null)
	var scrap_before: int = inventory.count_of(scrap)
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(int(loot.search_seconds * 30.0))
	check(interaction.get_hold_progress() > 0.3 and interaction.get_hold_progress() < 0.8, "progress bar fills while searching")
	await frames(int(loot.search_seconds * 30.0) + 8)
	Input.action_release(&"interact")
	check(inventory.count_of(scrap) > scrap_before, "searching gives metal scrap (%d -> %d)" % [scrap_before, inventory.count_of(scrap)])
	check(loot.is_searched(wreck), "the wreck is now searched")
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Already searched"), "searched wreck shows Already searched")
	var count_after: int = inventory.count_of(scrap)
	check(loot.search(me, inventory, wreck) == "Already searched" and inventory.count_of(scrap) == count_after,
		"a second search finds nothing")

	# --- Respawn ------------------------------------------------------------------
	var saved_respawn: float = loot.wreck_respawn_seconds
	loot._searched_until[loot._key(wreck)] = loot._clock + 0.5
	await frames(40)
	check(not loot.is_searched(wreck), "a searched wreck fills up again after its respawn time")
	loot.wreck_respawn_seconds = saved_respawn

	# --- Parts keep their condition --------------------------------------------------
	var rich := loot.wreck_table.duplicate() as LootTable
	rich.entry_chance = 1.0
	rich.rolls = 3
	var saved_table: LootTable = loot.wreck_table
	loot.wreck_table = rich
	for slot in inventory.slot_count:
		inventory.remove(slot, inventory.count_at(slot))
	var second := wrecks[1] as Node3D
	var message: String = loot.search(me, inventory, second)
	var part_slots: Array[int] = []
	for slot in inventory.slot_count:
		if inventory.item_at(slot) != null and inventory.item_at(slot) != scrap:
			part_slots.append(slot)
	var kept: bool = not part_slots.is_empty()
	for slot: int in part_slots:
		var condition: float = VehiclePartsService.item_condition(inventory, slot)
		kept = kept and condition >= 10.0 and condition <= 90.0 and message.contains("(%d%%)" % roundi(condition))
	check(kept, "found parts carry a random condition into the inventory (%s)" % message)
	if not part_slots.is_empty():
		var condition: float = VehiclePartsService.item_condition(inventory, part_slots[0])
		var item: ItemDefinition = inventory.item_at(part_slots[0])
		var other := PlayerInventory.new()
		inventory.move_to_empty(part_slots[0], other)
		check(other.item_at(0) == item and VehiclePartsService.item_condition(other, 0) == condition, "condition survives moving the part")

	# --- Full inventory ---------------------------------------------------------------
	var filler: ItemDefinition = load("res://resources/items/revolver.tres")
	for slot in inventory.slot_count:
		inventory.remove(slot, inventory.count_at(slot))
		inventory.put(slot, filler)
	var third := wrecks[2] as Node3D
	check(loot.search(me, inventory, third) == "Inventory full" and not loot.is_searched(third), "full inventory: nothing taken, wreck stays full")
	for slot in inventory.slot_count:
		inventory.remove(slot, inventory.count_at(slot))
	inventory.put(0, filler)
	inventory.put(1, filler)
	inventory.put(2, filler)
	inventory.put(3, filler)
	var needs_two: Array[Dictionary] = [{"item": scrap, "count": 1, "state": {}}, {"item": filler, "count": 1, "state": {}}]
	check(not LootService.fits(inventory, needs_two), "all finds must fit together, not only each one")
	for slot in inventory.slot_count:
		inventory.remove(slot, inventory.count_at(slot))
	loot.wreck_table = saved_table

	# --- Pickups at points of interest ----------------------------------------------
	var field: IslandHeightfield = loot.world.heightfield
	check(loot.spots.size() >= 10, "part pickup spots at points of interest (%d)" % loot.spots.size())
	var off_road: bool = true
	var off_yards: bool = true
	var near_site: bool = true
	var sites: Array[Vector3] = loot.sites()
	for spot: Transform3D in loot.spots:
		var local: Vector3 = loot.world.to_local(spot.origin)
		off_road = off_road and not field.is_on_road(local.x, local.z)
		for yard: Node in get_nodes_in_group(Junkyard.GROUP):
			off_yards = off_yards and (yard as Node3D).global_position.distance_to(spot.origin) >= loot.junkyard_clearance
		var closest: float = INF
		for site: Vector3 in sites:
			closest = minf(closest, Vector2(site.x, site.z).distance_to(Vector2(spot.origin.x, spot.origin.z)))
		near_site = near_site and closest <= loot.site_max_radius + 0.5
	check(off_road and off_yards and near_site, "pickups lie at sites, off roads and outside junkyards")
	var gas_station: bool = false
	for node: Node in get_nodes_in_group(&"salvage_landmarks"):
		for spot: Transform3D in loot.spots:
			gas_station = gas_station or spot.origin.distance_to((node as Node3D).global_position) < loot.site_max_radius + 1.0
	check(gas_station, "a pickup lies at a gas station or ruin")
	var pois: Array[Node] = get_nodes_in_group(IslandPois.GROUP)
	var poi_spots: bool = pois.size() >= 6
	var poi_clear: bool = true
	var rich_spots: int = 0
	for poi: Node in pois:
		var at: Vector3 = (poi as Node3D).global_position
		var local: Vector3 = loot.world.to_local(at)
		# The sealed tunnel and the broken end stand on the last metre of their road.
		if not poi.get_meta(&"poi_kind") in ["sealed_tunnel", "cliff_end"]:
			poi_clear = poi_clear and not field.is_on_road(local.x, local.z)
		for camp: Dictionary in field.camps:
			poi_clear = poi_clear and Vector2(camp["x"], camp["z"]).distance_to(Vector2(local.x, local.z)) >= 600.0
		for other: Node in pois:
			if other != poi:
				poi_clear = poi_clear and (other as Node3D).global_position.distance_to(at) >= 85.0
		var here: int = 0
		for spot: Transform3D in loot.spots:
			if spot.origin.distance_to(at) <= loot.site_max_radius + 1.0:
				here += 1
				if poi.get_meta(&"loot_tier") == "rich" and loot.table_at(spot.origin) == loot.rich_table:
					rich_spots += 1
		poi_spots = poi_spots and here > 0
	check(poi_spots, "every point of interest has loot spots (%d POIs)" % pois.size())
	check(poi_clear, "points of interest are off roads, 600 m from camps with separate pads")
	check(rich_spots > 0 and loot.table_at(Vector3(1e6, 0, 1e6)) == loot.poi_table, "the better points of interest roll the rich table")
	var near_camp: bool = false
	for spot: Transform3D in loot.spots:
		var local: Vector3 = loot.world.to_local(spot.origin)
		for camp: Dictionary in field.camps:
			near_camp = near_camp or Vector2(camp["x"], camp["z"]).distance_to(Vector2(local.x, local.z)) < float(camp["radius"]) + loot.site_max_radius
	check(not near_camp, "no pickups in camps")
	var filled: int = 0
	for pickup: PartPickup in loot.pickups:
		if pickup != null:
			filled += 1
	check(filled == loot.spots.size(), "every spot starts with a part (%d/%d)" % [filled, loot.spots.size()])
	var again: Array[Transform3D] = loot.find_spots()
	var same: bool = again.size() == loot.spots.size()
	for index in mini(again.size(), loot.spots.size()):
		same = same and again[index].origin.is_equal_approx(loot.spots[index].origin)
	check(same, "pickup spots are seeded")
	var index: int = 0
	while loot.pickups[index] == null:
		index += 1
	var pickup: PartPickup = loot.pickups[index]
	var part: ItemDefinition = pickup.item
	var part_condition: float = pickup.state["condition"]
	check(pickup.collect(inventory) and VehiclePartsService.item_condition(inventory, 0) == part_condition and inventory.item_at(0) == part,
		"picking a part up keeps its condition")
	await frames(2)
	check(loot.pickups[index] == null, "the spot is empty after pickup")
	loot.respawn_player_distance = 0.0
	loot._refill_at[index] = loot._clock + 0.3
	await frames(10)
	check(loot.pickups[index] == null, "it stays empty until the respawn time")
	await frames(30)
	check(loot.pickups[index] != null and loot.pickups[index].global_position.is_equal_approx(loot.spots[index].origin),
		"a new part appears on the same spot after the respawn time")
	for slot in inventory.slot_count:
		inventory.put(slot, filler)
	check(not loot.pickups[index].collect(inventory) and is_instance_valid(loot.pickups[index]), "full inventory: the part stays on the ground")

	print("loot test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)
