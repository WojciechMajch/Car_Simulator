extends SceneTree
## Run with godot --headless --path . -s tools/test_inventory.gd

func _initialize() -> void:
	call_deferred("run")


func frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func run() -> void:
	var scene := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var camera := scene.get_node(^"PlayerCamera") as PlayerCamera
	var kit := camera.get_node(^"Equipment") as PlayerEquipment
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	var car := scene.get_node(^"Car") as RigidBody3D
	var trunk := car.get_node(^"Trunk") as VehicleTrunk
	var tank := car.get_node(^"FuelTank") as VehicleFuel
	var player := camera.target as PlayerController
	await frames(36)
	assert(kit.inventory.slot_count == 5)
	var revolver := kit.equipped_item as RevolverController
	assert(revolver != null and revolver.rounds() == 6)
	assert(revolver.fire())
	revolver.reload()
	revolver.tick(0.7)
	assert(revolver.rounds() == 5)
	var gun_state: Dictionary = kit.inventory.state_at(0)
	# Scrap stacks: the second one joins the first slot.
	assert(kit.inventory.try_add(MetalScrapPickup.ITEM))
	assert(kit.inventory.try_add(MetalScrapPickup.ITEM))
	assert(kit.inventory.count_at(2) == 2 and kit.inventory.item_at(3) == null)
	var single := ItemDefinition.new()
	single.item_name = "Single test item"
	assert(kit.inventory.try_add(single))
	assert(kit.inventory.item_at(3) == single and not is_same(kit.inventory.state_at(2), kit.inventory.state_at(3)))

	kit.inventory.select(1)
	var can := kit.equipped_item as EquippedJerryCan
	assert(can != null and can.fuel_liters() == 0.0)
	var cache := FuelCache.new()
	scene.add_child(cache)
	cache.global_position = player.global_position
	var use_e := InputEventAction.new()
	use_e.action = &"trunk_interact"
	use_e.pressed = true
	Input.action_press("trunk_interact")
	interaction._unhandled_input(use_e)
	await frames(15)
	Input.action_release("trunk_interact")
	assert(can.fuel_liters() > 0.3)
	assert(is_equal_approx(cache.fuel_liters + can.fuel_liters(), 7.5))
	cache.queue_free()
	player.set_physics_process(false)
	player.global_position = tank.global_position
	tank.fuel_liters = 4.0
	Input.action_press("trunk_interact")
	interaction._unhandled_input(use_e)
	await frames(7)
	Input.action_release("trunk_interact")
	assert(tank.fuel_liters > 4.0 and can.fuel_liters() > 0.0)
	var fuel: float = can.fuel_liters()

	player.global_position = trunk.global_position
	var shift_e := InputEventKey.new()
	shift_e.physical_keycode = KEY_E
	shift_e.pressed = true
	shift_e.shift_pressed = true
	interaction._unhandled_input(shift_e)
	assert(kit.is_trunk_open() and kit.equipped_item == null and player.controls_locked)
	await frames(2)
	var panel: TrunkInventoryPanel = kit._trunk_panel
	var columns: int = mini(trunk.inventory.slot_count, panel.TRUNK_COLUMNS)
	var left: float = (panel.size.x - (5 * 66.0 - 8.0) - 90.0 - (columns * 66.0 - 8.0)) * 0.5
	var player_slot_one := Vector2(left + 29.0, panel.size.y * 0.5 - 25.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.shift_pressed = true
	click.position = player_slot_one
	panel._gui_input(click)
	assert(kit.inventory.item_at(0) == null and trunk.inventory.item_at(0) is RevolverDefinition)
	assert(is_same(gun_state, trunk.inventory.state_at(0)) and int(gun_state["rounds"]) == 5)
	assert(kit.inventory.move_or_swap(1, trunk.inventory, 0))
	assert(trunk.inventory.item_at(0) is JerryCanDefinition and kit.inventory.item_at(1) is RevolverDefinition)
	assert(is_equal_approx(float(trunk.inventory.state_at(0)["fuel_liters"]), fuel))
	assert(kit.inventory.move_to_empty(2, trunk.inventory))
	assert(kit.inventory.move_or_swap(3, kit.inventory, 4))
	assert(kit.inventory.move_to_empty(4, trunk.inventory))
	assert(not kit.inventory.move_or_swap(4, trunk.inventory, 0))
	assert(trunk.inventory.move_to_empty(1, kit.inventory))
	assert(trunk.inventory.move_to_empty(2, kit.inventory))
	assert(trunk.inventory.move_to_empty(0, kit.inventory))
	var generic_pickup := ItemPickup.new()
	generic_pickup.item = ItemDefinition.new()
	generic_pickup.item.item_name = "Generic test item"
	scene.add_child(generic_pickup)
	assert(generic_pickup.collect(kit.inventory))
	assert(not generic_pickup.collect(kit.inventory))
	assert(kit.inventory.item_at(4).item_name == "Generic test item")
	# Every slot is taken, but scrap still fits on its stack; a new kind does not.
	assert(kit.inventory.item_at(0) == MetalScrapPickup.ITEM and kit.inventory.count_at(0) == 2)
	assert(kit.inventory.try_add(MetalScrapPickup.ITEM) and kit.inventory.count_at(0) == 3)
	assert(not kit.inventory.try_add(ItemDefinition.new()))
	assert(kit.inventory.try_add(MetalScrapPickup.ITEM, MetalScrapPickup.ITEM.max_stack - 3))
	assert(not kit.inventory.try_add(MetalScrapPickup.ITEM))
	assert(not kit.inventory.move_to_empty(0, kit.inventory))

	interaction._unhandled_input(use_e)
	assert(not kit.is_trunk_open() and not player.controls_locked)
	kit.inventory.select(1)
	revolver = kit.equipped_item as RevolverController
	assert(revolver != null and revolver.rounds() == 5 and revolver.reload_phase < 0)
	revolver.reload()
	revolver.tick(2.0)
	assert(revolver.rounds() == 6)
	kit.inventory.select(3)
	can = kit.equipped_item as EquippedJerryCan
	assert(can != null and is_equal_approx(can.fuel_liters(), fuel))
	kit.inventory.select(0)
	assert(kit.equipped_item != null and kit.equipped_item.status_text().is_empty())
	var seat := car.get_node(^"DriverSeat") as DriverSeat
	interaction._enter(seat)
	assert(seat.occupied and kit.equipped_item == null)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	interaction._try_exit()
	assert(not seat.occupied and kit.inventory.selected == 0 and kit.equipped_item != null)
	kit._audio.stop()
	await create_timer(0.65).timeout
	print("PASS: fuel transfer, trunk quick move and swaps, separate item state, full inventory and equipped lifecycle")
	quit()
