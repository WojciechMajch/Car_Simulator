class_name TrunkInventoryPanel
extends Control

const SLOT_SIZE: float = 58.0
const GAP: float = 8.0
const TRUNK_COLUMNS: int = 6

var player_inventory: PlayerInventory
var trunk: VehicleTrunk
var _drag_source: int = -1
var _drag_trunk: bool = false
## Right-button drag moves half the stack.
var _drag_half: bool = false


func show_trunk(value: VehicleTrunk) -> void:
	if is_instance_valid(trunk) and trunk.inventory.slots_changed.is_connected(queue_redraw):
		trunk.inventory.slots_changed.disconnect(queue_redraw)
	trunk = value
	if trunk != null:
		trunk.inventory.slots_changed.connect(queue_redraw)
	_drag_source = -1
	queue_redraw()


func _draw() -> void:
	if player_inventory == null or not is_instance_valid(trunk) or trunk.inventory == null:
		return
	var font: Font = get_theme_default_font()
	var player_width: float = player_inventory.slot_count * (SLOT_SIZE + GAP) - GAP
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
	draw_string(font, Vector2(left, top + grid_height + 28.0), "Drag to move or merge · Right-drag to split · Shift + click to transfer · E to close", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#c5b99d"))


func _draw_inventory(inventory: PlayerInventory, is_trunk: bool, left: float, top: float) -> void:
	for index in inventory.slot_count:
		var column: int = index % TRUNK_COLUMNS if is_trunk else index
		var row: int = floori(float(index) / float(TRUNK_COLUMNS)) if is_trunk else 0
		var rect := Rect2(Vector2(left + column * (SLOT_SIZE + GAP), top + row * (SLOT_SIZE + GAP)), Vector2(SLOT_SIZE, SLOT_SIZE))
		var selected: bool = index == inventory.selected and not is_trunk
		draw_rect(rect, Color("#39382f") if selected else Color("#1b201e"))
		draw_rect(rect, Color("#e0b17c") if selected else Color("#737366"), false, 2.0 if selected else 1.0)
		var item: ItemDefinition = inventory.item_at(index)
		if item != null and item.icon != null:
			draw_texture_rect(item.icon, rect.grow(-9.0), false)
		if inventory.count_at(index) > 1:
			EquipmentHud.draw_count(self, get_theme_default_font(), rect, inventory.count_at(index))
		if _drag_source == index and _drag_trunk == is_trunk:
			draw_rect(rect, Color(0.75, 0.65, 0.4, 0.3))


func _gui_input(event: InputEvent) -> void:
	if not is_instance_valid(trunk) or not event is InputEventMouseButton:
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	var button: MouseButton = mouse_event.button_index
	if button != MOUSE_BUTTON_LEFT and button != MOUSE_BUTTON_RIGHT:
		return
	if _drag_source >= 0 and not mouse_event.pressed and (button == MOUSE_BUTTON_RIGHT) != _drag_half:
		return
	if mouse_event.pressed:
		var hit: Dictionary = _slot_at(mouse_event.position)
		if hit.is_empty():
			return
		var inventory: PlayerInventory = trunk.inventory if hit.trunk else player_inventory
		if inventory.item_at(int(hit.index)) == null:
			return
		if mouse_event.shift_pressed and button == MOUSE_BUTTON_LEFT:
			var target: PlayerInventory = player_inventory if inventory == trunk.inventory else trunk.inventory
			inventory.move_to_empty(int(hit.index), target)
			queue_redraw()
			accept_event()
			return
		_drag_source = int(hit.index)
		_drag_trunk = hit.trunk
		_drag_half = button == MOUSE_BUTTON_RIGHT
		queue_redraw()
		accept_event()
	elif _drag_source >= 0:
		var target: Dictionary = _slot_at(mouse_event.position)
		if not target.is_empty():
			var source_inventory: PlayerInventory = trunk.inventory if _drag_trunk else player_inventory
			var target_inventory: PlayerInventory = trunk.inventory if target.trunk else player_inventory
			if _drag_half:
				var half: int = ceili(source_inventory.count_at(_drag_source) / 2.0)
				source_inventory.move_amount(_drag_source, target_inventory, int(target.index), half)
			else:
				source_inventory.move_or_swap(_drag_source, target_inventory, int(target.index))
		_drag_source = -1
		queue_redraw()
		accept_event()


func _slot_at(position: Vector2) -> Dictionary:
	var player_width: float = player_inventory.slot_count * (SLOT_SIZE + GAP) - GAP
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
