extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_salvage.gd

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var island: IslandWorld = scene.get_node("IslandWorld")
	var manager := island.scrap_spawns
	var interaction: VehicleInteraction = scene.get_node("VehicleInteraction")
	var player: PlayerController = scene.get_node("Player")
	var camera: PlayerCamera = scene.get_node("PlayerCamera")
	var kit: PlayerEquipment = camera.get_node("Equipment")
	var flags: Vector3i
	var wrecks: Array[Node] = get_nodes_in_group(AbandonedWreck.GROUP)
	var poi_wrecks: int = 0
	for node: Node in wrecks:
		var wreck := node as AbandonedWreck
		if wreck.has_meta("poi"):
			# Scenic wrecks, on its pad and never on a road.
			poi_wrecks += 1
			assert(island._road_index.clearance(wreck.position.x, wreck.position.z) >= 8.0)
			continue
		var region: int = wreck.get_meta("wreck_region")
		flags[region] += 1
		var point: Vector3 = wreck.position
		var clearance: float = island._road_index.clearance(point.x, point.z)
		# Never on a road, in a camp, on a site pad or in a junkyard.
		assert(clearance >= 55.0 if region == 2 else clearance >= 2.0 and clearance < 14.0)
		assert(not island.heightfield.is_in_camp(point.x, point.z))
		for yard: Node3D in get_nodes_in_group(Junkyard.GROUP):
			assert(yard.global_position.distance_to(wreck.global_position) > 60.0)
		assert(wreck.get_node("Shell").mesh != null and wreck.get_child_count() == 3)
	assert(flags == Vector3i(26, 20, 20))
	assert(poi_wrecks == island._pois.wrecks_placed and poi_wrecks >= 20)
	assert(wrecks.size() == island.wreck_count + poi_wrecks)
	assert(island.wreck_count >= 60 and island.wreck_count <= 70)
	await frames(485)
	assert(manager._active.size() == manager.target_count)
	assert(manager._pending.is_empty())
	assert(get_nodes_in_group(FuelCache.GROUP).size() == 48)
	var trunk := scene.get_node("Car/Trunk") as VehicleTrunk
	assert(kit.inventory.item_at(1) is JerryCanDefinition)
	assert(kit.inventory.move_to_empty(1, trunk.inventory))
	for slot in kit.inventory.slot_count:
		if kit.inventory.item_at(slot) == MetalScrapPickup.ITEM:
			kit.inventory.put(slot, null)
	var initial: Dictionary = manager._active.duplicate()
	var all: Array = manager._active.values()
	var quadrants: Array[int] = [0, 0, 0, 0]
	for i: int in all.size():
		var a: Vector3 = all[i].global_position
		var cell: int = (1 if a.x > 0 else 0) + (2 if a.z > 0 else 0)
		quadrants[cell] += 1
		assert(absf(a.y - island.heightfield.get_surface_height(a.x, a.z)) < 0.06)
		for j: int in range(i):
			assert(a.distance_to(all[j].global_position) > manager.minimum_scrap_spacing - 0.06)
	print("POPULATION ", all[0].global_position, " quadrants ", quadrants)
	assert(quadrants.min() > 5)
	manager.minimum_respawn_delay = 0.1
	manager.maximum_respawn_delay = 0.1
	manager.minimum_player_respawn_distance = 100000.0
	player.set_physics_process(false)
	camera.set_process(false)
	var interact := InputEventAction.new()
	interact.action = &"interact"
	interact.pressed = true
	for slot: int in range(1, 6):
		var scrap: MetalScrapPickup = all[slot - 1]
		if slot == 5:
			# Fill the inventory: a full scrap stack and three other items.
			kit.inventory.put(1, MetalScrapPickup.ITEM, MetalScrapPickup.ITEM.max_stack)
			for other: int in range(2, 5):
				var filler := ItemDefinition.new()
				filler.item_name = "Filler %d" % other
				kit.inventory.put(other, filler)
		player.global_position = scrap.global_position + Vector3(0, 0.85, 0.9)
		camera.global_position = scrap.global_position + Vector3(0, 1.15, 1.4)
		camera.look_at(scrap.global_position + Vector3.UP * 0.13)
		await frames(2)
		assert(interaction.prompt_label.text.begins_with("Press F to pick up Metal Scrap"))
		interaction._unhandled_input(interact)
		await frames(3)
		if slot < 5:
			# Pickups fill the existing stack first.
			assert(kit.inventory.item_at(1) == MetalScrapPickup.ITEM and kit.inventory.count_at(1) == slot)
			assert(kit.inventory.item_at(2) == null and not is_instance_valid(scrap))
		else:
			assert(is_instance_valid(scrap) and interaction.message_label.text == "Inventory full")
	assert(kit.inventory.item_at(0) is RevolverDefinition)
	kit.inventory.select(3)
	assert(not (kit.equipped_item is RevolverController))
	kit.inventory.select(0)
	assert((kit.equipped_item as RevolverController).rounds() == 6)
	assert(manager._active.size() == manager.target_count - 4 and manager._pending.size() == 4)
	await frames(140)
	assert(manager._active.size() == manager.target_count - 4)
	assert(manager._pending.size() == 4)
	manager.minimum_player_respawn_distance = 200
	var car: Node3D = scene.get_node("Car")
	var seat := car.get_node("DriverSeat") as DriverSeat
	interaction._enter(seat)
	assert(interaction.get_occupied_seat() == seat and kit.equipped_item == null)
	assert(not manager._far_from_players(seat.global_position + Vector3(199.9, 0, 0), [interaction]))
	assert(manager._far_from_players(seat.global_position + Vector3(201.0, 0, 0), [interaction]))
	await frames(370)
	assert(manager._active.size() == manager.target_count and manager._pending.is_empty())
	var replaced: int
	for id: int in manager._active:
		if initial.has(id):
			continue
		replaced += 1
		var scrap: MetalScrapPickup = manager._active[id]
		assert(scrap.global_position.distance_to(seat.global_position) >= 200)
	assert(replaced == 4)
	interaction._try_exit()
	await frames(2)
	assert((kit.equipped_item as RevolverController).rounds() == 6 and kit.inventory.item_at(1) == MetalScrapPickup.ITEM)
	print("PASS: distribution, terrain and spacing, F pickup and full inventory, blocked retries, seated exclusion, and replacement count")
	quit()
