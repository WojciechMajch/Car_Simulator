extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_vehicle_parts.gd
##
## Engine parts: every vehicle gets a parts state wired into the drivetrain
## hook, hooded cars use their real hood, the others a service point; intact
## cars change nothing (factor 1.0); removing and installing through a held F
## at an open hood, with the engine off, on the player's own or a free car,
## keeping the part's condition and working with inventory stacks.
## Single player only.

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


func run() -> void:
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(30)
	var service := VehiclePartsService.find(self)
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	var player := scene.get_node(^"Player") as PlayerController
	var camera := scene.get_node(^"PlayerCamera") as PlayerCamera
	var kit := camera.get_node(^"Equipment") as PlayerEquipment
	var inventory: PlayerInventory = kit.inventory
	var me: int = interaction.get_peer_id()
	check(service != null, "parts service in the scene")

	# --- Every vehicle is wired ---------------------------------------------------
	var hooded: Array[String] = ["res://vehicles/kingsley_eldoro.tscn", "res://vehicles/volkswerk_passant.tscn",
		"res://vehicles/crawford_homestead.tscn"]
	for vehicle: Node in scene.find_children("*", "RigidBody3D", true, false):
		var drivetrain := vehicle.get("drivetrain") as Drivetrain
		if drivetrain == null:
			continue
		var state := VehiclePartsState.of(vehicle)
		var rig := VehiclePartsRig.of(vehicle)
		check(state != null and rig != null and drivetrain.modifiers == state, "%s has parts wired into its drivetrain" % vehicle.name)
		if state == null:
			continue
		check(state.get_slots().size() == 9, "%s has 9 part slots" % vehicle.name)
		if true:
			var real_hood: bool = hooded.has(vehicle.scene_file_path)
			check((rig.access is VehicleServicePoint) != real_hood and rig.uses_engine_model == real_hood,
				"%s uses %s" % [vehicle.name, "its hood and engine model" if real_hood else "a service point"])
		check(state.can_start() and is_equal_approx(state.get_power_factor(), 1.0) and is_equal_approx(state.get_fuel_factor(), 1.0),
			"%s intact: start allowed, power and fuel factor 1.0" % vehicle.name)

	# Layouts can differ per vehicle model.
	var custom := VehiclePartsLayout.new()
	custom.vehicle_scenes = PackedStringArray(["res://vehicles/billiard.tscn"])
	custom.slots.assign([service.default_layout.slots[0]])
	service.layouts.append(custom)
	var extra := (load("res://vehicles/billiard.tscn") as PackedScene).instantiate() as RigidBody3D
	extra.position = Vector3(0, -500, 0)
	extra.freeze = true
	scene.add_child(extra)
	await frames(2)
	check(VehiclePartsState.of(extra) != null and VehiclePartsState.of(extra).get_slots().size() == 1,
		"a per-model layout is used for that model")
	service.layouts.erase(custom)
	extra.queue_free()

	# The rig only takes aim while the hood is open; missing parts hide.
	var car := scene.get_node(^"VolkswerkPassant") as RigidBody3D
	VehicleOwnership.set_owner_id(car, me)
	car.freeze = true
	var state := VehiclePartsState.of(car)
	var rig := VehiclePartsRig.of(car)
	var hood := rig.access
	var target: VehiclePartTarget = rig.targets[&"spark_plugs"]
	check(target.collision_layer == 0, "slots not aimable with the hood closed")
	check(service.remove_part(me, inventory, car, &"spark_plugs") == VehiclePartsService.ERR_CLOSED, "closed hood refuses work")
	hood.toggle()
	await frames(2)
	check(target.collision_layer == ItemPickup.QUERY_LAYER, "slots aimable with the hood open")

	# --- Rules ------------------------------------------------------------------
	for slot in inventory.slot_count:
		inventory.put(slot, null)
	var drivetrain := car.get("drivetrain") as Drivetrain
	drivetrain.engine.set_running(true)
	check(service.remove_part(me, inventory, car, &"spark_plugs") == VehiclePartsService.ERR_ENGINE_RUNNING,
		"running engine refuses work")
	drivetrain.engine.set_running(false)
	VehicleOwnership.set_owner_id(car, me + 1000)
	check(service.remove_part(me, inventory, car, &"spark_plugs") == VehiclePartsService.ERR_NOT_YOURS, "someone else's car refused")
	VehicleOwnership.set_owner_id(car, me)

	# --- Remove and install with a held F -----------------------------------------
	state.set_condition(&"spark_plugs", 64.0)
	player.set_physics_process(false)
	camera.set_process(false)
	var aim := func(slot_id: StringName) -> void:
		var at: Vector3 = rig.slot_position(slot_id)
		player.global_position = at + car.global_basis * Vector3(0, -0.6, -1.4)
		camera.global_position = at + car.global_basis * Vector3(0, 0.7, -1.3)
		camera.look_at(at)
	aim.call(&"spark_plugs")
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Hold F to remove Spark Plug (64%)"), "prompt offers removing with condition")
	var meshes: Array[Node] = car.find_child("EngineMount", true, false).find_children("spark_plug*", "MeshInstance3D", true, false)
	check(not meshes.is_empty() and (meshes[0] as MeshInstance3D).material_overlay != null, "aimed slot is highlighted")
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(int(service.remove_seconds * 30.0))
	check(interaction.get_hold_progress() > 0.3 and interaction.get_hold_progress() < 0.8 and state.has_part(&"spark_plugs"),
		"progress bar fills while F is held")
	await frames(int(service.remove_seconds * 30.0) + 6)
	Input.action_release(&"interact")
	var plug: ItemDefinition = state.get_slot(&"spark_plugs").item
	var plug_slot: int = _slot_of(inventory, plug)
	check(not state.has_part(&"spark_plugs") and plug_slot >= 0, "spark plug removed into the inventory")
	check(plug_slot >= 0 and is_equal_approx(VehiclePartsService.item_condition(inventory, plug_slot), 64.0), "removed part keeps its 64 %")
	check(interaction.message_label.text.contains("Removed Spark Plug (64%)"), "removal reported")
	interaction._update_offered_seat()
	check(not (meshes[0] as MeshInstance3D).visible or (meshes[0] as MeshInstance3D).material_overlay != null,
		"missing part hidden (ghost only while aimed)")

	# Hood closed: no target, no highlight, no panel, F does not start work.
	inventory.select(0)
	hood.toggle()
	await frames(2)
	aim.call(&"oil_filter")
	await frames(2)
	interaction._update_offered_seat()
	check(interaction._find_aimed_hold_target() == null and not interaction.prompt_label.text.contains("Hold F"),
		"closed hood: no part target, no hold prompt")
	var filter_meshes: Array[Node] = car.find_child("EngineMount", true, false).find_children("*", "MeshInstance3D", true, false).filter(
		func(node: Node) -> bool: return String(node.name).matchn("oil_filter*"))
	check(not filter_meshes.is_empty() and (filter_meshes[0] as MeshInstance3D).material_overlay == null, "closed hood: nothing glows")
	check(not interaction._parts_panel.visible, "closed hood: no parts panel")
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(int(service.remove_seconds * 60.0) + 6)
	Input.action_release(&"interact")
	check(interaction.get_hold_progress() == 0.0 and state.has_part(&"oil_filter"), "closed hood: holding F removes nothing")
	if interaction.get_occupied_seat() != null:
		interaction._try_exit()
		await frames(2)
	player.set_physics_process(false)
	# Hood open: the same F works; closing it halfway cancels and changes nothing.
	hood.toggle()
	await frames(2)
	aim.call(&"oil_filter")
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Hold F to remove Oil Filter") and interaction._parts_panel.visible,
		"open hood: target, prompt and panel back")
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(int(service.remove_seconds * 30.0))
	check(interaction.get_hold_progress() > 0.2, "removal under way")
	hood.toggle()
	await frames(int(service.remove_seconds * 60.0))
	Input.action_release(&"interact")
	check(interaction.get_hold_progress() == 0.0 and state.has_part(&"oil_filter") and _slot_of(inventory, state.get_slot(&"oil_filter").item) < 0,
		"closing the hood mid-way cancels, nothing changes")
	hood.toggle()
	await frames(2)
	inventory.select(plug_slot)
	aim.call(&"spark_plugs")
	await frames(2)

	# Letting go early cancels.
	inventory.select(plug_slot)
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Hold F to install Spark Plug (64%)"), "prompt offers installing the held part")
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(20)
	Input.action_release(&"interact")
	await frames(3)
	check(interaction.get_hold_progress() == 0.0 and not state.has_part(&"spark_plugs"), "letting go cancels the install")
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(int(service.install_seconds * 60.0) + 6)
	Input.action_release(&"interact")
	check(state.has_part(&"spark_plugs") and is_equal_approx(state.get_condition(&"spark_plugs"), 64.0)
		and inventory.item_at(plug_slot) == null, "held spark plug installed with its condition")

	# Wrong item, and an occupied slot.
	inventory.put(0, MetalScrapPickup.ITEM, 5)
	check(service.install_part(me, inventory, car, &"battery", 0).begins_with("Remove the old"), "occupied slot refuses a second part")
	service.remove_part(me, inventory, car, &"battery")
	check(service.install_part(me, inventory, car, &"battery", 0).begins_with("Hold a Battery"), "wrong item refused")
	check(inventory.count_at(0) == 5, "refused install keeps the held stack")

	# Inventory stacks: a full inventory refuses removal; a full scrap stack does not take the part.
	var battery: ItemDefinition = state.get_slot(&"battery").item
	var battery_slot: int = _slot_of(inventory, battery)
	check(battery_slot >= 0 and VehiclePartsService.item_condition(inventory, battery_slot) == 100.0, "battery removed at 100 %")
	check(service.install_part(me, inventory, car, &"battery", battery_slot) == "" and inventory.count_at(0) == 5,
		"battery back in, scrap stack untouched")
	for slot in inventory.slot_count:
		inventory.put(slot, MetalScrapPickup.ITEM, 20)
	check(service.remove_part(me, inventory, car, &"radiator") == VehiclePartsService.ERR_INVENTORY_FULL and state.has_part(&"radiator"),
		"full inventory (full stacks) refuses removal")
	inventory.put(4, MetalScrapPickup.ITEM, 3)
	check(service.remove_part(me, inventory, car, &"radiator") == VehiclePartsService.ERR_INVENTORY_FULL,
		"a part never joins a scrap stack")
	inventory.put(4, null)
	check(service.remove_part(me, inventory, car, &"radiator") == "" and inventory.item_at(4) == state.get_slot(&"radiator").item
		and inventory.count_at(4) == 1, "part goes to the free slot as a single item")

	# --- Service point on a car without a hood ------------------------------------
	var billiard := scene.get_node(^"Billiard") as RigidBody3D
	VehicleOwnership.set_owner_id(billiard, me)
	billiard.freeze = true
	var point_rig := VehiclePartsRig.of(billiard)
	check(point_rig.access is VehicleServicePoint and point_rig.access.get_parent() == billiard, "service point added at runtime")
	player.global_position = (billiard.get_node(^"FuelTank") as Node3D).global_position
	await frames(1)
	check(interaction._find_nearest_hood() != point_rig.access, "service point does not take E at the fuel filler")
	player.global_position = point_rig.access.global_position + billiard.global_basis.z * -0.8
	await frames(2)
	check(interaction._find_nearest_hood() == point_rig.access, "service point offered like a hood")
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Press E to open hood"), "service point opens with E")
	point_rig.access.toggle()
	await frames(2)
	var billiard_state := VehiclePartsState.of(billiard)
	for slot in inventory.slot_count:
		inventory.put(slot, null)
	check(service.remove_part(me, inventory, billiard, &"air_filter") == "" and not billiard_state.has_part(&"air_filter"),
		"part removed at the service point")
	check(service.install_part(me, inventory, billiard, &"air_filter", _slot_of(inventory, billiard_state.get_slot(&"air_filter").item)) == "",
		"part installed at the service point")
	point_rig.access.toggle()
	hood.toggle()
	await frames(2)
	interaction._update_offered_seat()
	check(not interaction._parts_panel.visible or interaction._parts_panel.state == null, "parts panel hides with closed hoods")

	print("vehicle parts test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _slot_of(inventory: PlayerInventory, item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1
