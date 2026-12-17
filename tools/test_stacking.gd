extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_stacking.gd
##
## Inventory stacks: adding fills stacks first, limits, removing part of a
## stack, splitting and merging (also in the trunk panel), quick moves,
## pickups, the item stack sizes and the count in the hotbar. Single player.

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", what)


func run() -> void:
	var scrap: ItemDefinition = MetalScrapPickup.ITEM
	var plug := load("res://resources/items/parts/spark_plug.tres") as ItemDefinition
	check(scrap.max_stack == 20, "scrap stacks to 20")
	for path: String in ["res://resources/items/revolver.tres", "res://resources/items/jerry_can.tres",
			"res://resources/items/parts/battery.tres", "res://resources/items/parts/spark_plug.tres"]:
		check((load(path) as ItemDefinition).max_stack == 1, "%s does not stack" % path.get_file())

	# --- Adding --------------------------------------------------------------
	var bag := PlayerInventory.new(3)
	check(bag.try_add(scrap) and bag.try_add(scrap) and bag.count_at(0) == 2 and bag.item_at(1) == null,
		"second scrap joins the first stack")
	check(bag.try_add(plug) and bag.item_at(1) == plug, "a part takes its own slot")
	check(not bag.try_add(plug, 1) or bag.item_at(2) == plug, "a second part takes another slot")
	check(bag.space_for(scrap) == 18, "room left on the scrap stack")
	check(not bag.try_add(scrap, 19) and bag.count_at(0) == 2, "too many is refused whole")
	check(bag.try_add(scrap, 18) and bag.count_at(0) == 20, "stack fills to its limit")
	check(not bag.try_add(scrap), "full stack and no empty slot refuses scrap")
	check(bag.count_of(scrap) == 20, "count_of totals the stacks")

	# --- Removing ------------------------------------------------------------
	check(bag.remove(0, 5) == 5 and bag.count_at(0) == 15, "part of a stack removed")
	check(bag.remove(0, 99) == 15 and bag.item_at(0) == null and bag.count_at(0) == 0, "removing the rest empties the slot")
	check(bag.remove(0, 1) == 0, "nothing to remove from an empty slot")

	# --- Overflow over several slots ------------------------------------------
	var big := PlayerInventory.new(4)
	check(big.try_add(scrap, 45) and big.count_at(0) == 20 and big.count_at(1) == 20 and big.count_at(2) == 5,
		"45 scrap fill 20 + 20 + 5")
	check(big.try_add(scrap, 15) and big.count_at(2) == 20 and big.item_at(3) == null, "partial stack topped up first")

	# --- Split and merge -----------------------------------------------------
	var a := PlayerInventory.new(3)
	a.put(0, scrap, 10)
	check(a.move_amount(0, a, 1, 4) and a.count_at(0) == 6 and a.count_at(1) == 4, "split 4 off a stack")
	check(a.move_or_swap(1, a, 0) and a.count_at(0) == 10 and a.item_at(1) == null, "dropping onto the same item merges")
	a.put(1, scrap, 15)
	check(a.move_or_swap(0, a, 1) and a.count_at(1) == 20 and a.count_at(0) == 5, "merge keeps the overflow in the source")
	a.put(2, plug)
	check(not a.move_amount(0, a, 2, 1), "cannot split onto a different item")
	check(a.move_or_swap(0, a, 2) and a.item_at(0) == plug and a.count_at(2) == 5, "different items swap with their counts")
	var b := PlayerInventory.new(2)
	b.put(0, scrap, 18)
	check(a.move_to_empty(2, b) and b.count_at(0) == 20 and b.count_at(1) == 3 and a.item_at(2) == null,
		"quick move tops up the other stack, rest to an empty slot")
	var c := PlayerInventory.new(1)
	c.put(0, scrap, 19)
	b.put(1, scrap, 4)
	check(b.move_to_empty(1, c) and c.count_at(0) == 20 and b.count_at(1) == 3, "quick move into a full target moves what fits")
	var lone := PlayerInventory.new(1)
	lone.put(0, plug)
	check(not b.move_to_empty(1, lone), "no room, nothing moves")

	# --- Equipped item stays when only the count changes -----------------------
	var signals: Array[int] = [0]
	var hand := PlayerInventory.new(2)
	hand.put(0, scrap, 3)
	hand.selection_changed.connect(func() -> void: signals[0] += 1)
	hand.try_add(scrap)
	hand.remove(0, 2)
	check(signals[0] == 0 and hand.count_at(0) == 2, "count changes do not re-equip")
	hand.remove(0, 2)
	check(signals[0] == 1, "emptying the selected slot re-equips")

	# --- In the game: pickups, hotbar, trunk panel ------------------------------
	var scene := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 20:
		await physics_frame
	var camera := scene.get_node(^"PlayerCamera") as PlayerCamera
	var kit := camera.get_node(^"Equipment") as PlayerEquipment
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	var player := camera.target as PlayerController
	var trunk := scene.get_node(^"Car/Trunk") as VehicleTrunk
	var inventory: PlayerInventory = kit.inventory
	for slot in inventory.slot_count:
		inventory.put(slot, null)
	inventory.put(3, scrap, 4)
	for i in 3:
		var pickup := ItemPickup.new()
		pickup.item = scrap
		scene.add_child(pickup)
		check(pickup.collect(inventory), "pickup %d collected" % i)
	check(inventory.count_at(3) == 7 and inventory.item_at(0) == null, "pickups fill the existing stack first")
	for slot in inventory.slot_count:
		if slot != 3:
			inventory.put(slot, plug)
	inventory.put(3, scrap, 20)
	var last := ItemPickup.new()
	last.item = scrap
	scene.add_child(last)
	check(not last.collect(inventory), "no pickup into a full inventory")
	last.queue_free()

	# Trunk: shift-click moves the whole stack, right-drag splits half.
	for slot in inventory.slot_count:
		inventory.put(slot, null)
	for slot in trunk.inventory.slot_count:
		trunk.inventory.put(slot, null)
	inventory.put(0, scrap, 9)
	player.global_position = trunk.global_position
	await physics_frame
	var shift_e := InputEventKey.new()
	shift_e.physical_keycode = KEY_E
	shift_e.pressed = true
	shift_e.shift_pressed = true
	interaction._unhandled_input(shift_e)
	check(kit.is_trunk_open(), "trunk opened")
	await process_frame
	await process_frame
	var panel: TrunkInventoryPanel = kit._trunk_panel
	var columns: int = mini(trunk.inventory.slot_count, panel.TRUNK_COLUMNS)
	var rows: int = ceili(float(trunk.inventory.slot_count) / panel.TRUNK_COLUMNS)
	var grid_height: float = rows * panel.SLOT_SIZE + (rows - 1) * panel.GAP
	var player_width: float = 5 * (panel.SLOT_SIZE + panel.GAP) - panel.GAP
	var left: float = (panel.size.x - player_width - 90.0 - (columns * (panel.SLOT_SIZE + panel.GAP) - panel.GAP)) * 0.5
	var top: float = (panel.size.y - grid_height - 50.0) * 0.5
	var player_slot := func(index: int) -> Vector2:
		return Vector2(left + index * (panel.SLOT_SIZE + panel.GAP) + 29.0, top + (grid_height - panel.SLOT_SIZE) * 0.5 + 29.0)
	var trunk_slot := func(index: int) -> Vector2:
		return Vector2(left + player_width + 90.0 + index * (panel.SLOT_SIZE + panel.GAP) + 29.0, top + 29.0)
	_click(panel, MOUSE_BUTTON_RIGHT, true, player_slot.call(0))
	_click(panel, MOUSE_BUTTON_RIGHT, false, trunk_slot.call(1))
	check(inventory.count_at(0) == 4 and trunk.inventory.count_at(1) == 5, "right-drag splits half into the trunk (9 -> 4 + 5)")
	_click(panel, MOUSE_BUTTON_LEFT, true, trunk_slot.call(1))
	_click(panel, MOUSE_BUTTON_LEFT, false, player_slot.call(0))
	check(inventory.count_at(0) == 9 and trunk.inventory.item_at(1) == null, "drag onto the same item merges back")
	_click(panel, MOUSE_BUTTON_LEFT, true, player_slot.call(0), true)
	check(inventory.item_at(0) == null and trunk.inventory.count_at(0) == 9, "shift-click moves the whole stack")
	interaction._unhandled_input(shift_e)

	# Hotbar shows the count.
	check(kit._hud.inventory == inventory and inventory.count_at(0) == 0, "hotbar reads the inventory counts")

	print("stacking test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _click(panel: Control, button: MouseButton, pressed: bool, at: Vector2, shift: bool = false) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = pressed
	click.position = at
	click.shift_pressed = shift
	panel._gui_input(click)
