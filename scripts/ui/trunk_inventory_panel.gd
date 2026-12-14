class_name TrunkInventoryPanel
extends Control

const SLOT_SIZE: float = 58.0
const GAP: float = 8.0
const PLAYER_SLOTS: int = 5
const TRUNK_COLUMNS: int = 6

var player_inventory: PlayerInventory
var trunk: VehicleTrunk
var _drag_source: int = -1
var _drag_trunk: bool = false


func _draw() -> void:
	if player_inventory == null or trunk == null or trunk.inventory == null:
		return
	var font: Font = get_theme_default_font()
	var player_width: float = PLAYER_SLOTS * SLOT_SIZE + (PLAYER_SLOTS - 1) * GAP
	var trunk_columns: int = mini(trunk.inventory.slot_count, TRUNK_COLUMNS)
	var trunk_rows: int = ceili(float(trunk.inventory.slot_count) / float(TRUNK_COLUMNS))
	var trunk_width: float = trunk_columns * SLOT_SIZE + (trunk_columns - 1) * GAP
	var grid_height: float = trunk_rows * SLOT_SIZE + (trunk_rows - 1) * GAP
	var total_width: float = player_width + 90.0 + trunk_width
	var left: float = (size.x - total_width) * 0.5
	var top: float = (size.y - grid_height - 50.0) * 0.5
	draw_rect(Rect2(Vector2(left - 24.0, top - 48.0), Vector2(total_width + 48.0, grid_height + 100.0)), Color(0.06, 0.07, 0.07, 0.94))
	draw_string(font, Vector2(left, top - 14.0), "INVENTORY", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#e1d7bc"))
	draw_string(font, Vector2(left + player_width + 90.0, top - 14.0), trunk.get_vehicle_name() + " TRUNK", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#e1d7bc"))
	_draw_inventory(player_inventory, false, left, top + (grid_height - SLOT_SIZE) * 0.5)
	_draw_inventory(trunk.inventory, true, left + player_width + 90.0, top)
	draw_string(font, Vector2(left, top + grid_height + 28.0), "Drag between slots · Shift + click to transfer · E to close", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#c5b99d"))


func _draw_inventory(inventory: PlayerInventory, is_trunk: bool, left: float, top: float) -> void:
	for index in inventory.slot_count:
		var column: int = index % TRUNK_COLUMNS if is_trunk else index
		var row: int = floori(float(index) / float(TRUNK_COLUMNS)) if is_trunk else 0
		var rect := Rect2(Vector2(left + column * (SLOT_SIZE + GAP), top + row * (SLOT_SIZE + GAP)), Vector2(SLOT_SIZE, SLOT_SIZE))
		var selected: bool = index == inventory.selected and not is_trunk
		draw_rect(rect, Color("#39382f") if selected else Color("#1b201e"))
		draw_rect(rect, Color("#e0b17c") if selected else Color("#737366"), false, 2.0 if selected else 1.0)
		var item: ItemDefinition = inventory.items[index]
		if item != null and item.icon != null:
			draw_texture_rect(item.icon, rect.grow(-9.0), false)
		if _drag_source == index and _drag_trunk == is_trunk:
			draw_rect(rect, Color(0.75, 0.65, 0.4, 0.3))


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	if mouse_event.pressed:
		var hit: Dictionary = _slot_at(mouse_event.position)
		if hit.is_empty():
			return
		var inventory: PlayerInventory = trunk.inventory if hit.trunk else player_inventory
		if mouse_event.shift_pressed:
			_transfer_one(inventory, int(hit.index))
			queue_redraw()
			accept_event()
			return
		_drag_source = int(hit.index)
		_drag_trunk = hit.trunk
		queue_redraw()
		accept_event()
	elif _drag_source >= 0:
		var target: Dictionary = _slot_at(mouse_event.position)
		if not target.is_empty() and bool(target.trunk) != _drag_trunk:
			_move_or_swap(_drag_trunk, _drag_source, bool(target.trunk), int(target.index))
		_drag_source = -1
		queue_redraw()
		accept_event()


func _slot_at(position: Vector2) -> Dictionary:
	var player_width: float = PLAYER_SLOTS * SLOT_SIZE + (PLAYER_SLOTS - 1) * GAP
	var trunk_columns: int = mini(trunk.inventory.slot_count, TRUNK_COLUMNS)
	var trunk_width: float = trunk_columns * SLOT_SIZE + (trunk_columns - 1) * GAP
	var total_width: float = player_width + 90.0 + trunk_width
	var left: float = (size.x - total_width) * 0.5
	var trunk_rows: int = ceili(float(trunk.inventory.slot_count) / float(TRUNK_COLUMNS))
	var grid_height: float = trunk_rows * SLOT_SIZE + (trunk_rows - 1) * GAP
	var top: float = (size.y - grid_height - 50.0) * 0.5
	var player_x: float = position.x - left
	var player_top: float = top + (grid_height - SLOT_SIZE) * 0.5
	if position.y >= player_top and position.y <= player_top + SLOT_SIZE and player_x >= 0.0 and player_x < player_width:
		var index: int = int(player_x / (SLOT_SIZE + GAP))
		if fmod(player_x, SLOT_SIZE + GAP) <= SLOT_SIZE:
			return {"trunk": false, "index": index}
	var trunk_x: float = position.x - (left + player_width + 90.0)
	var trunk_y: float = position.y - top
	if trunk_x >= 0.0 and trunk_x < trunk_width and trunk_y >= 0.0 and trunk_y < grid_height:
		var column: int = int(trunk_x / (SLOT_SIZE + GAP))
		var row: int = int(trunk_y / (SLOT_SIZE + GAP))
		if fmod(trunk_x, SLOT_SIZE + GAP) <= SLOT_SIZE and fmod(trunk_y, SLOT_SIZE + GAP) <= SLOT_SIZE:
			var index: int = row * TRUNK_COLUMNS + column
			if index < trunk.inventory.slot_count:
				return {"trunk": true, "index": index}
	return {}


func _transfer_one(source: PlayerInventory, source_slot: int) -> void:
	var target: PlayerInventory = player_inventory if source == trunk.inventory else trunk.inventory
	var target_slot: int = _first_empty(target)
	if target_slot >= 0:
		_copy_slot(source, source_slot, target, target_slot)


func _move_or_swap(source_trunk: bool, source_slot: int, target_trunk: bool, target_slot: int) -> void:
	var source: PlayerInventory = trunk.inventory if source_trunk else player_inventory
	var target: PlayerInventory = trunk.inventory if target_trunk else player_inventory
	var source_item: ItemDefinition = source.items[source_slot]
	var target_item: ItemDefinition = target.items[target_slot]
	var source_state: Dictionary = source.states[source_slot].duplicate(true)
	var target_state: Dictionary = target.states[target_slot].duplicate(true)
	if source == target:
		source.put_with_state(source_slot, target_item, target_state)
		source.put_with_state(target_slot, source_item, source_state)
		return
	source.put_with_state(source_slot, target_item, target_state)
	target.put_with_state(target_slot, source_item, source_state)


func _copy_slot(source: PlayerInventory, source_slot: int, target: PlayerInventory, target_slot: int) -> void:
	target.put_with_state(target_slot, source.items[source_slot], source.states[source_slot])
	source.put(source_slot, null)


func _first_empty(inventory: PlayerInventory) -> int:
	for index in inventory.slot_count:
		if inventory.items[index] == null:
			return index
	return -1
