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
	for vehicle: Node in scene.find_children("*", "RigidBody3D", true, false):
		var drivetrain := vehicle.get("drivetrain") as Drivetrain
		if drivetrain == null:
			continue
		var state := VehiclePartsState.of(vehicle)
		var rig := VehiclePartsRig.of(vehicle)
		check(state != null and rig != null and drivetrain.modifiers == state, "%s has parts wired into its drivetrain" % vehicle.name)
		if state == null:
			continue
		# Cylinders and slots come from the fitted engine (diesels have no ignition parts).
		var mount := VehiclePartsService.mount_of(vehicle)
		var engine: EngineDefinition = mount.engine_item if mount != null else null
		var expected_cylinders: int = engine.cylinders if engine != null else 4
		var expected_slots: int = engine.part_ids().size() if engine != null else 8 + expected_cylinders
		check(state.cylinders == expected_cylinders and state.get_slots().size() == expected_slots,
			"%s has %d cylinders and %d slots" % [vehicle.name, expected_cylinders, expected_slots])
		if true:
			var real_hood: bool = vehicle.get_node_or_null(^"Hood") is VehicleHood
			check((rig.access is VehicleServicePoint) != real_hood and rig.uses_engine_model == real_hood,
				"%s uses %s" % [vehicle.name, "its hood and engine model" if real_hood else "a service point"])
		var wear: VehiclePartsWear = service.wear_for(vehicle)
		if wear == null:
			check(state.overall_condition() == 1.0, "%s (no wear profile) starts intact" % vehicle.name)
		else:
			check(state.overall_condition() < 1.0, "%s starts with worn or missing parts" % vehicle.name)
			var again := VehiclePartsState.new()
			again.setup(state.layout, 1, state.cylinders, state.is_diesel)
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
	var target: VehiclePartTarget = rig.targets[&"spark_plugs_1"]
	check(target.collision_layer == 0, "slots not aimable with the hood closed")
	check(service.remove_part(me, inventory, car, &"spark_plugs_1") == VehiclePartsService.ERR_CLOSED, "closed hood refuses work")
	hood.toggle()
	await frames(2)
	check(target.collision_layer == ItemPickup.QUERY_LAYER, "slots aimable with the hood open")

	# --- Rules ------------------------------------------------------------------
	for slot in inventory.slot_count:
		inventory.put(slot, null)
	var drivetrain := car.get("drivetrain") as Drivetrain
	drivetrain.engine.set_running(true)
	check(service.remove_part(me, inventory, car, &"spark_plugs_1") == VehiclePartsService.ERR_ENGINE_RUNNING,
		"running engine refuses work")
	drivetrain.engine.set_running(false)
	VehicleOwnership.set_owner_id(car, me + 1000)
	check(service.remove_part(me, inventory, car, &"spark_plugs_1") == VehiclePartsService.ERR_NOT_YOURS, "someone else's car refused")
	VehicleOwnership.set_owner_id(car, me)

	# --- Remove and install with a held F -----------------------------------------
	state.set_condition(&"spark_plugs_1", 64.0)
	player.set_physics_process(false)
	camera.set_process(false)
	var aim := func(slot_id: StringName) -> void:
		var at: Vector3 = rig.slot_position(slot_id)
		player.global_position = at + car.global_basis * Vector3(0, -0.6, -1.4)
		camera.global_position = at + car.global_basis * Vector3(0, 0.7, -1.3)
		camera.look_at(at)
	aim.call(&"spark_plugs_1")
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Hold F to remove Spark Plug 1 (64%)"), "prompt offers removing with condition")
	var meshes: Array[Node] = car.find_child("EngineMount", true, false).find_children("spark_plug_1", "MeshInstance3D", true, false)
	check(not meshes.is_empty() and (meshes[0] as MeshInstance3D).material_overlay != null, "aimed slot is highlighted")
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(int(service.remove_seconds * 30.0))
	check(interaction.get_hold_progress() > 0.3 and interaction.get_hold_progress() < 0.8 and state.has_part(&"spark_plugs_1"),
		"progress bar fills while F is held")
	await frames(int(service.remove_seconds * 30.0) + 6)
	Input.action_release(&"interact")
	var plug: ItemDefinition = state.get_slot(&"spark_plugs_1").item
	var plug_slot: int = _slot_of(inventory, plug)
	check(not state.has_part(&"spark_plugs_1") and plug_slot >= 0, "spark plug removed into the inventory")
	check(plug_slot >= 0 and is_equal_approx(VehiclePartsService.item_condition(inventory, plug_slot), 64.0), "removed part keeps its 64 %")
	check(interaction.message_label.text.contains("Removed Spark Plug 1 (64%)"), "removal reported")
	interaction._update_offered_seat()
	check((meshes[0] as MeshInstance3D).visible and (meshes[0] as MeshInstance3D).material_override != null,
		"removed part stays as a ghost")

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
	check(not interaction._parts_panel.is_open, "closed hood: no parts panel")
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
	check(interaction.prompt_label.text.contains("Hold F to remove Oil Filter") and interaction._parts_panel.is_open,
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
	aim.call(&"spark_plugs_1")
	await frames(2)

	# Letting go early cancels.
	inventory.select(plug_slot)
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Hold F to install Spark Plug 1 (64%)"), "prompt offers installing the held part")
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(20)
	Input.action_release(&"interact")
	await frames(3)
	check(interaction.get_hold_progress() == 0.0 and not state.has_part(&"spark_plugs_1"), "letting go cancels the install")
	Input.action_press(&"interact")
	interaction._unhandled_input(press)
	await frames(int(service.install_seconds * 60.0) + 6)
	Input.action_release(&"interact")
	check(state.has_part(&"spark_plugs_1") and is_equal_approx(state.get_condition(&"spark_plugs_1"), 64.0)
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
	# The sedan is the one car without a hood: it gets a service point.
	var billiard := scene.get_node(^"Car") as RigidBody3D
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
	check(not interaction._parts_panel.is_open or interaction._parts_panel.state == null, "parts panel hides with closed hoods")

	# --- Empty slots are easy to see ----------------------------------------------
	var ghost_mesh := car.find_child("EngineMount", true, false).find_child("spark_plug_2", true, false) as MeshInstance3D
	_restore(state)
	if not hood.is_open:
		hood.toggle()
	player.global_position = car.global_position + car.global_basis * Vector3(0, 0, -4.0)
	await frames(2)
	interaction._update_offered_seat()
	var spare_slot: int = 3
	inventory.put(spare_slot, null)
	inventory.select(0)
	inventory.put(0, null)
	state.take_part(&"spark_plugs_2")
	state.take_part(&"air_filter")
	await frames(1)
	var fill := ghost_mesh.material_override as StandardMaterial3D
	var outline := ghost_mesh.material_overlay as StandardMaterial3D
	check(ghost_mesh.visible and fill != null and fill.no_depth_test and fill.albedo_color.a < 0.9
		and fill == rig._fills[VehiclePartsRig.Tint.MISSING], "empty slot: see-through ghost while the hood is open")
	check(outline != null and outline.grow and outline.no_depth_test and outline.albedo_color.r > outline.albedo_color.g,
		"empty slot: red-orange outline")
	var alpha_before: float = fill.albedo_color.a
	await process_frame
	await create_timer(0.25).timeout
	check(not is_equal_approx(fill.albedo_color.a, alpha_before), "ghost pulses")
	var plug_label: Label3D = rig.labels[&"spark_plugs_2"]
	check(plug_label.visible and plug_label.text == "Spark Plug 2 – MISSING" and plug_label.billboard == BaseMaterial3D.BILLBOARD_ENABLED
		and plug_label.no_depth_test and (plug_label.get_child(0) as Sprite3D).texture != null,
		"empty slot: floating label with icon facing the camera")
	check(not (rig.labels[&"spark_plugs_1"] as Label3D).visible, "fitted slot has no label")
	# A matching part in the hotbar: fitting slots green, other empty slots grey.
	inventory.put(spare_slot, state.get_slot(&"spark_plugs_2").item)
	inventory.select(spare_slot)
	aim.call(&"radiator")
	await frames(2)
	interaction._update_offered_seat()
	var filter_ghost: MeshInstance3D = rig._visuals[&"air_filter"][0]
	check(rig.tint_of(&"spark_plugs_2") == VehiclePartsRig.Tint.FITS and ghost_mesh.material_override == rig._fills[VehiclePartsRig.Tint.FITS]
		and plug_label.modulate.g > plug_label.modulate.r, "held spark plug: empty plug slot turns green")
	check(rig.tint_of(&"air_filter") == VehiclePartsRig.Tint.OTHER and filter_ghost.material_override == rig._fills[VehiclePartsRig.Tint.OTHER],
		"held spark plug: other empty slots grey")
	inventory.select(0)
	interaction._update_offered_seat()
	check(rig.tint_of(&"spark_plugs_2") == VehiclePartsRig.Tint.MISSING, "nothing fitting held: back to red")
	# Worn parts are marked.
	state.set_condition(&"oil_filter", 22.0)
	state.set_condition(&"radiator", 5.0)
	var oil_mesh: MeshInstance3D = rig._visuals[&"oil_filter"][0]
	var radiator_mesh: MeshInstance3D = rig._visuals[&"radiator"][0]
	rig.highlight(&"")
	check(oil_mesh.material_overlay == rig._worn and radiator_mesh.material_overlay == rig._bad, "worn parts marked yellow, very worn red")
	# Panel rows: clicking one highlights its slot in the bay.
	var panel: VehiclePartsPanel = interaction._parts_panel
	check(panel.is_open and panel.state == state, "panel shows this car")
	var row_index: int = state.get_slots().find(state.get_slot(&"oil_filter"))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(40, VehiclePartsPanel.HEADER + row_index * VehiclePartsPanel.ROW + 8)
	panel._gui_input(click)
	interaction._update_offered_seat()
	check(panel.focused == &"oil_filter" and rig._focus == &"oil_filter" and oil_mesh.material_overlay == rig._glow,
		"clicking a panel row highlights the slot")
	panel._gui_input(click)
	interaction._update_offered_seat()
	check(rig._focus == &"", "clicking again clears it")
	# Closed: nothing shows.
	hood.toggle()
	await frames(2)
	check(not ghost_mesh.visible and not plug_label.visible and oil_mesh.material_overlay == null, "closed hood: no ghosts, labels or marks")
	hood.toggle()
	await frames(2)
	_restore(state)
	# Service point grid: missing red with MISSING, the fitting slot green.
	var grid_state := VehiclePartsState.of(billiard)
	var grid_rig := VehiclePartsRig.of(billiard)
	_restore(grid_state)
	grid_state.take_part(&"battery")
	grid_rig.access.toggle()
	await frames(2)
	var battery_icon := grid_rig._visuals[&"battery"][0] as Sprite3D
	var battery_label: Label3D = grid_rig.labels[&"battery"]
	check(battery_icon.visible and battery_icon.modulate.r > battery_icon.modulate.g + 0.2 and battery_label.visible
		and battery_label.text.ends_with("MISSING"), "service point: missing battery red with MISSING")
	grid_rig.set_held_item(grid_state.get_slot(&"battery").item)
	check(battery_icon.modulate.g > battery_icon.modulate.r, "service point: fitting slot green")
	grid_rig.set_held_item(null)
	grid_rig.access.toggle()
	await frames(2)
	_restore(grid_state)

	# --- Effects: worn parts --------------------------------------------------------
	var sedan := scene.get_node(^"Car") as RigidBody3D
	sedan.freeze = true
	var parts := VehiclePartsState.of(sedan)
	var sedan_rig := VehiclePartsRig.of(sedan)
	var engine_drive := sedan.get("drivetrain") as Drivetrain
	var tank := sedan.get_node(^"FuelTank") as VehicleFuel
	_restore(parts)
	for id: StringName in [&"spark_plugs_1", &"spark_plugs_3", &"fuel_injectors", &"air_filter", &"battery"]:
		parts.set_condition(id, 72.0)
	check(is_equal_approx(parts.get_power_factor(), 1.0) and is_equal_approx(parts.get_fuel_factor(), 1.0),
		"parts above 70 % still give factor 1.0")
	_restore(parts)
	parts.set_condition(&"spark_plugs_2", 20.0)
	check(parts.get_power_factor() < 0.85 and parts.get_power_factor() > 0.7, "a worn spark plug costs some power (%.2f)" % parts.get_power_factor())
	_restore(parts)
	parts.set_condition(&"ignition_coils", 0.0)
	check(parts.get_power_factor() < 0.8, "worn ignition coil costs power")
	_restore(parts)
	parts.set_condition(&"fuel_injectors", 10.0)
	check(parts.get_power_factor() < 0.85 and parts.get_fuel_factor() > 1.3, "worn injectors: less power, more fuel")
	# End to end through the fuel hook: same idle time, more fuel burnt.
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

	# Misfires: the same for the same seed, none with good ignition.
	var a_state := VehiclePartsState.new()
	var b_state := VehiclePartsState.new()
	var c_state := VehiclePartsState.new()
	for each: VehiclePartsState in [a_state, b_state, c_state]:
		each.setup(parts.layout, 4242, 4)
	c_state.parts_seed = 99
	var pattern := func(target_state: VehiclePartsState) -> String:
		var out: String = ""
		for tick in 600:
			target_state.simulate(1.0 / 60.0, true, 0.4)
			if tick % VehiclePartsState.MISFIRE_WINDOW_TICKS == 0:
				out += "x" if target_state.is_misfiring() else "."
		return out
	for each: VehiclePartsState in [a_state, b_state, c_state]:
		each.set_condition(&"spark_plugs_1", 10.0)
	var pa: String = pattern.call(a_state)
	check(pa.contains("x") and pa == pattern.call(b_state), "worn plugs misfire, same seed gives the same misfires")
	check(pa != pattern.call(c_state), "another seed misfires differently")
	_restore(a_state)
	check(not pattern.call(a_state).contains("x"), "good ignition never misfires")

	# Heat with a good and a bad radiator.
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
	check(b_state.temperature >= VehiclePartsState.CRITICAL_TEMP and hot_after > 30.0,
		"worn radiator overheats, but slowly (%d s to the warning)" % hot_after)

	# Real car: critical heat stalls it, no restart until cooled, HUD reads it.
	var refused: Array[String] = []
	var sounds: Array[StringName] = []
	parts.start_refused.connect(func(reason: String, sound: StringName) -> void:
		refused.append(reason)
		sounds.append(sound))
	_restore(parts)
	engine_drive.engine.set_running(true)
	parts.temperature = VehiclePartsState.OVERHEAT_TEMP + 8.0
	check(parts.get_power_factor() < 0.85, "overheated engine loses power")
	parts.temperature = VehiclePartsState.CRITICAL_TEMP + 1.0
	await frames(2)
	check(not engine_drive.is_engine_running() and parts.is_overheated() and refused.back() == "Engine overheated",
		"critical heat stalls the engine")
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

	# --- Effects: missing parts, one check per row of the table -------------------
	var try_start := func() -> bool:
		engine_drive.engine.set_running(false)
		engine_drive.toggle_engine()
		var started: bool = engine_drive.is_engine_running()
		engine_drive.engine.set_running(false)
		return started
	# Battery: no start, click.
	_restore(parts)
	parts.take_part(&"battery")
	check(not try_start.call() and refused.back() == "Engine won't start: Battery missing" and sounds.back() == VehiclePartsState.SOUND_CLICK
		and sedan_rig.last_starter_sound() == VehiclePartsSounds.get_sound(VehiclePartsState.SOUND_CLICK),
		"battery missing: no start, click")
	parts.set_condition(&"battery", 5.0)
	check(not try_start.call() and refused.back().ends_with("Battery dead") and sounds.back() == VehiclePartsState.SOUND_CLICK,
		"dead battery: no start, click")
	var click_sound: AudioStreamWAV = VehiclePartsSounds.get_sound(VehiclePartsState.SOUND_CLICK)
	var crank_sound: AudioStreamWAV = VehiclePartsSounds.get_sound(VehiclePartsState.SOUND_CRANK)
	check(click_sound.data.size() > 2000 and click_sound.get_length() < 0.5 and crank_sound.get_length() > 1.0,
		"click and crank sounds generated in code")
	# All spark plugs: cranks, no start.
	_restore(parts)
	for slot: VehiclePartSlot in parts.slots_in(&"spark_plugs"):
		parts.take_part(slot.id)
	check(not try_start.call() and refused.back() == "Engine won't start: Spark plugs missing" and sounds.back() == VehiclePartsState.SOUND_CRANK,
		"all spark plugs missing: cranks, no start")
	# Some spark plugs: runs, -25 % each on a 4-cylinder, heavy misfires.
	_restore(parts)
	parts.take_part(&"spark_plugs_2")
	check(try_start.call(), "one spark plug missing: starts")
	check(is_equal_approx(parts.get_power_factor(), 0.75), "one of four plugs missing: 75 %% power (%.2f)" % parts.get_power_factor())
	parts.take_part(&"spark_plugs_4")
	check(is_equal_approx(parts.get_power_factor(), 0.5), "two of four plugs missing: 50 % power")
	_restore(a_state)
	a_state.take_part(&"spark_plugs_2")
	var plug_misfires: String = pattern.call(a_state)
	check(plug_misfires.count("x") > plug_misfires.length() * 0.3, "missing spark plug: heavy misfires (%d/%d)" % [plug_misfires.count("x"), plug_misfires.length()])
	# Coil, injector, cable: no start.
	for group: StringName in [&"ignition_coils", &"fuel_injectors", &"ignition_cable"]:
		_restore(parts)
		parts.take_part(group)
		var label: String = parts.get_slot(group).item.item_name
		check(not try_start.call() and refused.back() == "Engine won't start: %s missing" % label and sounds.back() == VehiclePartsState.SOUND_CRANK,
			"%s missing: no start" % label)
	# Pistons: runs at most ~30 %, shakes, dies soon.
	_restore(parts)
	parts.take_part(&"pistons")
	check(try_start.call(), "piston missing: starts")
	check(parts.get_power_factor() <= 0.3 + 0.001, "piston missing: at most 30 % power")
	_restore(a_state)
	a_state.take_part(&"pistons")
	var piston_misfires: String = pattern.call(a_state)
	check(piston_misfires.count("x") > piston_misfires.length() * 0.4, "piston missing: heavy shaking (misfires)")
	engine_drive.toggle_engine()
	await frames(int(parts.effects.missing_piston_stall_seconds * 60.0 * 0.5))
	check(engine_drive.is_engine_running(), "piston missing: runs for a moment")
	await frames(int(parts.effects.missing_piston_stall_seconds * 60.0 * 0.5) + 10)
	check(not engine_drive.is_engine_running() and refused.back() == "Engine died: Piston missing", "piston missing: engine dies after a short time")
	# Air filter: -20 % power, +30 % fuel.
	_restore(parts)
	parts.take_part(&"air_filter")
	check(try_start.call() and is_equal_approx(parts.get_power_factor(), 0.8) and is_equal_approx(parts.get_fuel_factor(), 1.3),
		"air filter missing: starts, 80 % power, 130 % fuel")
	# Oil filter: heats faster.
	_restore(a_state)
	_restore(b_state)
	b_state.take_part(&"oil_filter")
	for second in 10:
		a_state.simulate(1.0, true, 0.5)
		b_state.simulate(1.0, true, 0.5)
	check(try_start.call() and b_state.temperature - VehiclePartsState.AMBIENT_TEMP > (a_state.temperature - VehiclePartsState.AMBIENT_TEMP) * 1.8,
		"oil filter missing: starts, heats much faster")
	# Radiator: runs, overheats after about 30-60 s of driving and dies.
	_restore(parts)
	parts.take_part(&"radiator")
	check(try_start.call(), "radiator missing: starts")
	_restore(c_state)
	c_state.take_part(&"radiator")
	var died_after: float = -1.0
	for tick in 120 * 60:
		c_state.simulate(1.0 / 60.0, true, 0.5)
		if not c_state.stall_reason().is_empty():
			died_after = tick / 60.0
			break
	check(died_after >= 30.0 and died_after <= 60.0 and c_state.stall_reason() == "Engine overheated",
		"radiator missing: overheats and dies after %.0f s of driving" % died_after)
	a_state.free()
	b_state.free()
	c_state.free()
	# Values come from the .tres.
	var tuned := parts.effects.duplicate() as VehiclePartsEffects
	tuned.missing_air_filter_power = 0.5
	parts.effects = tuned
	parts.take_part(&"air_filter")
	check(is_equal_approx(parts.get_power_factor(), 0.5), "effects are tunable in the resource")
	parts.effects = VehiclePartsState.DEFAULT_EFFECTS
	check(VehiclePartsState.DEFAULT_EFFECTS.resource_path == "res://resources/vehicle_parts/missing_effects.tres", "effects loaded from missing_effects.tres")
	_restore(parts)

	# --- Prices --------------------------------------------------------------------
	var yards: Array[Junkyard] = []
	for node: Node in get_nodes_in_group(Junkyard.GROUP):
		yards.append(node as Junkyard)
	var yard: Junkyard = yards[0]
	var full_price: int = yard.vehicle_sell_price(sedan)
	check(full_price == JunkyardPricing.apply(yard.catalog.vehicle_sell_price(sedan), yard.pricing.vehicle_sell_multiplier if yard.pricing else 1.0),
		"intact car sells at full price")
	parts.take_part(&"battery")
	parts.set_condition(&"pistons", 20.0)
	check(yard.vehicle_sell_price(sedan) < full_price, "worn or missing parts lower the sale price")
	_restore(parts)
	# Buying and selling straight away never pays, in any pair of yards.
	var no_profit: bool = true
	var cheaper_when_worn: bool = true
	var cars_checked: int = 0
	for seller: Junkyard in yards:
		for bay in seller.get_bay_count():
			var display: Node3D = seller.get_bay_vehicle(bay)
			if display == null:
				continue
			var display_parts := VehiclePartsState.of(display)
			var worn_price: int = seller.vehicle_price(display)
			for buyer: Junkyard in yards:
				no_profit = no_profit and worn_price > buyer.vehicle_sell_price(display)
			var saved: Dictionary = {}
			for slot: VehiclePartSlot in display_parts.get_slots():
				saved[slot.id] = display_parts.get_condition(slot.id)
			_restore(display_parts)
			cheaper_when_worn = cheaper_when_worn and worn_price <= seller.vehicle_price(display)
			for buyer: Junkyard in yards:
				no_profit = no_profit and seller.vehicle_price(display) > buyer.vehicle_sell_price(display)
			for slot: VehiclePartSlot in display_parts.get_slots():
				display_parts.take_part(slot.id)
			for buyer: Junkyard in yards:
				no_profit = no_profit and seller.vehicle_price(display) > buyer.vehicle_sell_price(display)
			for id: StringName in saved:
				if saved[id] < 0.0:
					display_parts.take_part(id)
				else:
					display_parts.set_condition(id, saved[id])
			cars_checked += 1
	check(cars_checked == 4 and no_profit, "buy then sell never makes money (%d display cars, worn, intact, stripped)" % cars_checked)
	check(cheaper_when_worn, "worn display cars cost less than intact ones")
	var tag_car: Node3D = yard.get_bay_vehicle(0)
	var tag := tag_car.get_node(^"JunkyardPriceTag") as JunkyardPriceTag
	var tag_parts := VehiclePartsState.of(tag_car)
	check(tag.get_label_text().contains("Condition %d%%" % roundi(tag_parts.overall_condition() * 100.0)), "price tag shows the condition")
	tag_parts.take_part(&"battery")
	check(tag.get_label_text().contains("Battery missing") and tag.get_label_text().contains(PlayerWallet.format(yard.vehicle_price(tag_car))),
		"price tag lists the missing battery and the new price")

	# --- Steam only when overheating ---------------------------------------------
	var lab := VehiclePartsState.new()
	lab.setup(parts.layout, 5, 4)
	_simulate(lab, 120.0, true, 1.0)
	check(lab.steam == 0.0, "intact engine never steams, even at the redline")
	for each: StringName in [&"pistons", &"oil_filter", &"fuel_injectors", &"air_filter"]:
		lab.set_condition(each, 0.0)
	lab.temperature = VehiclePartsState.NORMAL_TEMP
	lab.clear_smoke()
	_simulate(lab, 20.0, false, 0.0)
	check(lab.steam == 0.0, "bad parts on a cool engine: no smoke at all")
	lab.temperature = 0.84 * VehiclePartsState.CRITICAL_TEMP
	check(lab.steam_target() == 0.0, "no steam below 85 % of the critical temperature")
	lab.temperature = 0.92 * VehiclePartsState.CRITICAL_TEMP
	var light_steam: float = lab.steam_target()
	lab.temperature = VehiclePartsState.CRITICAL_TEMP
	check(light_steam > 0.0 and light_steam < 0.8 and lab.steam_target() == 1.0,
		"steam from 85 %%, denser up to overheating (%.2f)" % light_steam)
	var hot_lab := VehiclePartsState.new()
	hot_lab.setup(parts.layout, 5, 4)
	hot_lab.take_part(&"radiator")
	var first_steam: float = -1.0
	for second in 90:
		_simulate(hot_lab, 1.0, true, 0.6)
		if first_steam < 0.0 and hot_lab.steam > 0.0:
			first_steam = hot_lab.temperature
	check(first_steam >= 0.85 * VehiclePartsState.CRITICAL_TEMP, "no radiator: steam only once it is near overheating (%.1f °C)" % first_steam)
	check(hot_lab.steam > 0.5, "overheated engine steams densely (%.2f)" % hot_lab.steam)
	var steam_hot: float = hot_lab.steam
	_simulate(hot_lab, 5.0, false, 0.0)
	var steam_after: float = hot_lab.steam
	_simulate(hot_lab, 40.0, false, 0.0)
	check(steam_after > 0.3 and hot_lab.steam < steam_after, "engine off: steam lingers, then fades (%.2f -> %.2f -> %.2f)" % [steam_hot, steam_after, hot_lab.steam])
	_simulate(hot_lab, 200.0, false, 0.0)
	check(hot_lab.steam == 0.0, "steam gone once the engine has cooled")
	var smoke_fx := VehiclePartsSmoke.of(sedan)
	check(smoke_fx != null and smoke_fx.emitter.visibility_range_end > 0.0 and smoke_fx.emitter.amount <= lab.smoke_settings.steam_particles,
		"one steam emitter with a particle budget and a visibility range")
	check(smoke_fx.get_children().filter(func(n: Node) -> bool: return n is GPUParticles3D).size() == 1, "no oil or soot emitters left")
	var passant_smoke := VehiclePartsSmoke.of(car)
	var passant_parts := VehiclePartsState.of(car)
	passant_parts.steam = 0.8
	passant_smoke._process(0.0)
	var closed_at: Vector3 = passant_smoke.emitter.position
	check(passant_smoke.emitter.emitting and is_equal_approx(passant_smoke.emitter.amount_ratio, 0.8), "particles follow the state's steam value")
	check(passant_smoke.hiss.playing, "strong steam hisses")
	rig.access.toggle()
	await frames(3)
	passant_parts.steam = 0.8
	passant_smoke._process(0.0)
	check(passant_smoke.emitter.position != closed_at, "open hood: steam rises straight from the engine bay")
	rig.access.toggle()
	passant_parts.clear_smoke()
	passant_smoke._process(0.0)
	check(not passant_smoke.emitter.emitting and not passant_smoke.hiss.playing, "no steam value, no particles")

	# --- Battery uses the engine model's mesh ---------------------------------------
	var battery_meshes: int = 0
	for path: String in ["res://vehicles/kingsley_eldoro.tscn", "res://vehicles/volkswerk_passant.tscn",
			"res://vehicles/crawford_homestead.tscn"]:
		var bay_car: Node = null
		for node: Node in scene.find_children("*", "RigidBody3D", true, false):
			if node.scene_file_path == path:
				bay_car = node
				break
		if bay_car == null:
			continue
		var bay_rig := VehiclePartsRig.of(bay_car)
		var visuals: Array = bay_rig._visuals[&"battery"]
		var mount: Node = bay_car.find_child("EngineMount", true, false)
		check(visuals.size() == 1 and mount.is_ancestor_of(visuals[0]) and String(visuals[0].name).begins_with("Cube"),
			"%s: battery slot is the model's battery mesh, no generated box" % bay_car.name)
		battery_meshes += 1
	check(battery_meshes == 3, "battery checked on every car with an engine model (%d)" % battery_meshes)
	var bay_state := VehiclePartsState.of(car)
	var bay_battery := rig._visuals[&"battery"][0] as GeometryInstance3D
	if rig.is_open():
		rig.access.toggle()
		await frames(3)
	bay_state.take_part(&"battery")
	await frames(1)
	var hidden_closed: bool = not bay_battery.visible
	rig.access.toggle()
	await frames(3)
	var ghost: bool = bay_battery.visible and (bay_battery as MeshInstance3D).material_override == rig._fills[VehiclePartsRig.Tint.MISSING]
	rig.access.toggle()
	await frames(3)
	bay_state.set_condition(&"battery", 100.0)
	await frames(1)
	check(hidden_closed and ghost and bay_battery.visible,
		"removed battery: mesh hidden, ghost with the hood open, back when fitted (%s %s %s)" % [hidden_closed, ghost, bay_battery.visible])

	# --- Wear over time ---------------------------------------------------------------
	var off_lab := VehiclePartsState.new()
	off_lab.setup(parts.layout, 5, 4)
	_simulate(off_lab, 600.0, false, 1.0, 1.0)
	check(off_lab.overall_condition() == 1.0, "no wear with the engine off")
	var idle_lab := VehiclePartsState.new()
	idle_lab.setup(parts.layout, 5, 4)
	var load_lab := VehiclePartsState.new()
	load_lab.setup(parts.layout, 5, 4)
	_simulate(idle_lab, 600.0, true, 0.0, 1.0)
	_simulate(load_lab, 600.0, true, 1.0, 1.0)
	var idle_loss: float = 100.0 - idle_lab.get_condition(&"air_filter")
	var load_loss: float = 100.0 - load_lab.get_condition(&"air_filter")
	check(idle_loss > 0.0 and load_loss > 10.0 * idle_loss, "wear: barely at idle, much more at high revs (%.3f vs %.3f %%)" % [idle_loss, load_loss])
	check(load_lab.get_condition(&"pistons") > load_lab.get_condition(&"air_filter"), "filters wear faster than pistons")
	var booked: float = load_lab.get_condition(&"air_filter")
	load_lab.simulate(1.0, true, 1.0)
	check(load_lab.get_condition(&"air_filter") == booked, "wear is booked every few seconds, not every frame")
	var hot_wear := VehiclePartsState.new()
	hot_wear.setup(parts.layout, 5, 4)
	for second in 600:
		hot_wear.temperature = VehiclePartsState.OVERHEAT_TEMP + 4.0
		hot_wear.simulate(1.0, true, 1.0)
	var hot_piston_loss: float = 100.0 - hot_wear.get_condition(&"pistons")
	var cool_piston_loss: float = 100.0 - load_lab.get_condition(&"pistons")
	check(hot_piston_loss > 3.0 * cool_piston_loss, "overheating wears pistons much faster (%.2f vs %.2f %%)" % [hot_piston_loss, cool_piston_loss])
	var long_lab := VehiclePartsState.new()
	long_lab.setup(parts.layout, 5, 4)
	# A worn radiator overheats in time; that faster wear is checked above.
	for second in roundi(2.95 * 3600.0):
		long_lab.temperature = VehiclePartsState.NORMAL_TEMP
		long_lab.simulate(1.0, true, 1.0)
	var lowest: float = 100.0
	for slot: VehiclePartSlot in long_lab.get_slots():
		lowest = minf(lowest, long_lab.get_condition(slot.id))
	check(lowest > 0.0, "no part reaches 0 %% before 3 h at full revs (lowest %.1f %%)" % lowest)
	for second in roundi(1.9 * 3600.0):
		long_lab.temperature = VehiclePartsState.NORMAL_TEMP
		long_lab.simulate(1.0, true, 1.0)
	check(long_lab.get_condition(&"air_filter") == 0.0 and long_lab.get_condition(&"pistons") > 0.0, "after 4.85 h filters are worn out, pistons still hold")
	for each: VehiclePartsState in [lab, hot_lab, off_lab, idle_lab, load_lab, hot_wear, long_lab]:
		each.free()

	print("vehicle parts test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _restore(state: VehiclePartsState) -> void:
	for slot: VehiclePartSlot in state.get_slots():
		state.set_condition(slot.id, 100.0)
	state.temperature = VehiclePartsState.AMBIENT_TEMP
	state._overheat_lock = false
	state._misfiring = false
	state._stall_reason = ""
	state._piston_seconds = 0.0
	state.clear_smoke()


func _simulate(state: VehiclePartsState, seconds: float, running: bool, rpm: float, step: float = 1.0 / 60.0) -> void:
	for tick in roundi(seconds / step):
		state.simulate(step, running, rpm)


func _slot_of(inventory: PlayerInventory, item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1
