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
		var wear: VehiclePartsWear = service.wear_for(vehicle)
		if wear == null:
			check(state.overall_condition() == 1.0, "%s (no wear profile) starts intact" % vehicle.name)
		else:
			check(state.overall_condition() < 1.0, "%s starts with worn or missing parts" % vehicle.name)
			var again := VehiclePartsState.new()
			again.setup(state.layout, 1)
			again.apply_wear(wear, state.parts_seed)
			var same: bool = true
			for slot: VehiclePartSlot in state.get_slots():
				same = same and again.get_condition(slot.id) == state.get_condition(slot.id)
			check(same, "%s wear is reproducible from its seed" % vehicle.name)
			again.free()
		_restore(state)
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

	# --- Effects ----------------------------------------------------------------
	var sedan := scene.get_node(^"Car") as RigidBody3D
	sedan.freeze = true
	var parts := VehiclePartsState.of(sedan)
	var engine_drive := sedan.get("drivetrain") as Drivetrain
	_restore(parts)
	for id: StringName in [&"spark_plugs", &"fuel_injectors", &"air_filter", &"battery"]:
		parts.set_condition(id, 72.0)
	check(is_equal_approx(parts.get_power_factor(), 1.0) and is_equal_approx(parts.get_fuel_factor(), 1.0),
		"parts above 70 % still give factor 1.0")

	# No battery: no start, and the driver is told why.
	parts.take_part(&"battery")
	var refused: Array[String] = []
	parts.start_refused.connect(func(reason: String) -> void: refused.append(reason))
	engine_drive.toggle_engine()
	check(not engine_drive.is_engine_running() and refused.size() == 1 and refused[0].contains("no battery"),
		"no battery: engine does not start, reason given")
	parts.set_condition(&"battery", 5.0)
	engine_drive.toggle_engine()
	check(not engine_drive.is_engine_running() and refused.back().contains("dead"), "dead battery: no start")
	parts.set_condition(&"battery", 100.0)
	parts.take_part(&"spark_plugs")
	engine_drive.toggle_engine()
	check(not engine_drive.is_engine_running(), "no spark plugs: no start")
	parts.set_condition(&"spark_plugs", 100.0)
	engine_drive.toggle_engine()
	check(engine_drive.is_engine_running(), "battery back: engine starts")
	engine_drive.engine.set_running(false)

	# Bad parts: less power, more fuel.
	parts.set_condition(&"spark_plugs", 20.0)
	var weak_ignition: float = parts.get_power_factor()
	check(weak_ignition < 0.85, "bad spark plugs cost power (%.2f)" % weak_ignition)
	parts.set_condition(&"spark_plugs", 100.0)
	parts.set_condition(&"ignition_coils", 0.0)
	check(parts.get_power_factor() < 0.8, "bad ignition coil costs power")
	_restore(parts)
	parts.take_part(&"air_filter")
	check(parts.get_power_factor() < 1.0 and parts.get_fuel_factor() > 1.0, "no air filter: less power, more fuel")
	_restore(parts)
	parts.set_condition(&"fuel_injectors", 10.0)
	check(parts.get_power_factor() < 0.85 and parts.get_fuel_factor() > 1.3, "bad injectors: less power, more fuel")
	# End to end through the fuel hook: same idle time, more fuel burnt.
	var tank := sedan.get_node(^"FuelTank") as VehicleFuel
	var burnt := func() -> float:
		tank.fuel_liters = 20.0
		engine_drive.engine.set_running(true)
		await frames(120)
		engine_drive.engine.set_running(false)
		return 20.0 - tank.fuel_liters
	var worn_burn: float = await burnt.call()
	_restore(parts)
	var good_burn: float = await burnt.call()
	check(good_burn > 0.0 and worn_burn > good_burn * 1.3, "worn injectors burn more fuel in the tank (%.4f vs %.4f L)" % [worn_burn, good_burn])

	# Misfires: only with worn ignition, the same for the same seed.
	var a_state := VehiclePartsState.new()
	var b_state := VehiclePartsState.new()
	var c_state := VehiclePartsState.new()
	for each: VehiclePartsState in [a_state, b_state, c_state]:
		each.setup(parts.layout, 4242)
	c_state.parts_seed = 99
	var pattern := func(target_state: VehiclePartsState, plugs: float) -> String:
		target_state.set_condition(&"spark_plugs", plugs)
		var out: String = ""
		for tick in 600:
			target_state.simulate(1.0 / 60.0, true, 0.4)
			if tick % VehiclePartsState.MISFIRE_WINDOW_TICKS == 0:
				out += "x" if target_state.is_misfiring() else "."
		return out
	var pa: String = pattern.call(a_state, 10.0)
	var pb: String = pattern.call(b_state, 10.0)
	var pc: String = pattern.call(c_state, 10.0)
	check(pa.contains("x") and pa == pb, "worn plugs misfire, same seed gives the same misfires")
	check(pa != pc, "another seed misfires differently")
	_restore(a_state)
	check(not pattern.call(a_state, 100.0).contains("x"), "good plugs never misfire")

	# Overheating: a good radiator holds normal temperature, a bad one overheats.
	_restore(a_state)
	for second in 600:
		a_state.simulate(1.0, true, 0.8)
	check(a_state.temperature > VehiclePartsState.NORMAL_TEMP - 5.0 and a_state.temperature < VehiclePartsState.HOT_TEMP,
		"good radiator holds about normal temperature (%.0f °C)" % a_state.temperature)
	_restore(b_state)
	b_state.set_condition(&"radiator", 10.0)
	var hot_after: float = -1.0
	for second in 600:
		b_state.simulate(1.0, true, 0.8)
		if hot_after < 0.0 and b_state.temperature >= VehiclePartsState.HOT_TEMP:
			hot_after = second
	check(b_state.temperature >= VehiclePartsState.CRITICAL_TEMP, "bad radiator overheats (%.0f °C)" % b_state.temperature)
	check(hot_after > 30.0, "overheating takes a while (%d s to the warning)" % hot_after)
	_restore(c_state)
	c_state.take_part(&"radiator")
	for second in 240:
		c_state.simulate(1.0, true, 0.3)
	check(c_state.temperature >= VehiclePartsState.HOT_TEMP, "no radiator overheats even at low revs")
	a_state.free()
	b_state.free()
	c_state.free()

	# Real car: at critical heat the engine stalls, power drops, and it will not
	# restart until cooled; the HUD shows the warning.
	_restore(parts)
	engine_drive.engine.set_running(true)
	parts.temperature = VehiclePartsState.OVERHEAT_TEMP + 8.0
	check(parts.get_power_factor() < 0.85, "overheated engine loses power")
	parts.temperature = VehiclePartsState.CRITICAL_TEMP + 1.0
	await frames(2)
	check(not engine_drive.is_engine_running() and parts.is_overheated(), "critical heat stalls the engine")
	engine_drive.toggle_engine()
	check(not engine_drive.is_engine_running() and refused.back().contains("too hot"), "no restart while too hot")
	parts.temperature = VehiclePartsState.RESTART_TEMP - 1.0
	await frames(1)
	engine_drive.toggle_engine()
	check(engine_drive.is_engine_running(), "restarts once cooled")
	engine_drive.engine.set_running(false)
	var cluster := InstrumentCluster.new()
	scene.add_child(cluster)
	cluster.show_vehicle(sedan)
	check(cluster._parts == parts, "HUD reads the engine temperature")
	cluster.queue_free()
	_restore(parts)

	# Resale value follows the parts.
	var yard := get_first_node_in_group(Junkyard.GROUP) as Junkyard
	var full_price: int = yard.vehicle_sell_price(sedan)
	check(full_price == JunkyardPricing.apply(yard.catalog.vehicle_sell_price(sedan), yard.pricing.vehicle_sell_multiplier if yard.pricing else 1.0),
		"intact car sells at full price")
	parts.take_part(&"battery")
	parts.set_condition(&"pistons", 20.0)
	check(yard.vehicle_sell_price(sedan) < full_price, "worn or missing parts lower the price")
	_restore(parts)

	print("vehicle parts test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _restore(state: VehiclePartsState) -> void:
	for slot: VehiclePartSlot in state.get_slots():
		state.set_condition(slot.id, 100.0)
	state.temperature = VehiclePartsState.AMBIENT_TEMP


func _slot_of(inventory: PlayerInventory, item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1
