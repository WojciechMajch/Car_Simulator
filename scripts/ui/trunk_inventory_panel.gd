class_name TrunkInventoryPanel
extends Control
## The player's slots next to the open trunk. Drag to move or merge, right-drag
## to split, Shift + click to transfer; Esc or E closes.

signal close_requested

const TRUNK_COLUMNS: int = 6
const SECTION_GAP: float = 48.0
const PADDING: float = 24.0
const HEADER: float = 48.0
const FOOTER: float = 44.0

var player_inventory: PlayerInventory
var trunk: VehicleTrunk
var is_open: bool = false
var _drag_source: int = -1
var _drag_trunk: bool = false
## Right-button drag moves half the stack.
var _drag_half: bool = false
var _mouse := Vector2(-1, -1)


## Opens the panel for `value`; null closes it.
func show_trunk(value: VehicleTrunk) -> void:
	if is_instance_valid(trunk) and trunk.inventory.slots_changed.is_connected(queue_redraw):
		trunk.inventory.slots_changed.disconnect(queue_redraw)
	_drag_source = -1
	_mouse = Vector2(-1, -1)
	if value != null:
		trunk = value
		trunk.inventory.slots_changed.connect(queue_redraw)
	# Closing keeps `trunk`: it is still drawn while it fades out.
	if is_open or value != null:
		is_open = value != null
		UiKit.fade(self, is_open)
	queue_redraw()


## Where a slot is drawn, in panel coordinates.
func slot_rect(is_trunk: bool, index: int) -> Rect2:
	var side: float = get_theme_constant(&"slot", &"UI")
	var step: float = side + get_theme_constant(&"gap", &"UI")
	var origin: Vector2 = _content().position + Vector2(0, HEADER)
	if is_trunk:
		origin.x += player_inventory.slot_count * step - (step - side) + SECTION_GAP
		@warning_ignore("integer_division")
		return Rect2(origin + Vector2(index % TRUNK_COLUMNS, index / TRUNK_COLUMNS) * step, Vector2(side, side))
	return Rect2(origin + Vector2(index * step, 0), Vector2(side, side))


## Headers, slots and footer, without the padding around them.
func _content() -> Rect2:
	var side: float = get_theme_constant(&"slot", &"UI")
	var gap: float = get_theme_constant(&"gap", &"UI")
	var columns: int = player_inventory.slot_count + mini(trunk.inventory.slot_count, TRUNK_COLUMNS)
	var rows: int = ceili(float(trunk.inventory.slot_count) / TRUNK_COLUMNS)
	var area := Vector2(columns * (side + gap) - 2 * gap + SECTION_GAP, HEADER + rows * (side + gap) - gap + FOOTER)
	return Rect2(((size - area) * 0.5).floor(), area)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(get_theme_color(&"dark", &"UI"), UiKit.SHADE_ALPHA))
	if player_inventory == null or not is_instance_valid(trunk) or trunk.inventory == null:
		return
	var content: Rect2 = _content()
	draw_style_box(get_theme_stylebox(&"panel", &"PanelContainer"), content.grow(PADDING))
	_draw_header("Inventory", slot_rect(false, 0).position.x, slot_rect(false, player_inventory.slot_count - 1).end.x)
	_draw_header(trunk.get_vehicle_name() + " trunk", slot_rect(true, 0).position.x, content.end.x)
	var hovered: Dictionary = _slot_at(_mouse)
	_draw_inventory(player_inventory, false, hovered)
	_draw_inventory(trunk.inventory, true, hovered)
	draw_string(get_theme_font(&"font", &"HintLabel"), Vector2(content.position.x, content.end.y - 6.0),
		"Drag: move or merge   ·   Right-drag: split   ·   Shift + click: transfer   ·   %s / %s: close"
			% [UiKit.key_name(&"trunk_interact"), UiKit.key_name(&"quit_game")],
		HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size", &"HintLabel"), get_theme_color(&"muted", &"UI"))
	if _drag_source >= 0:
		_draw_dragged()


func _draw_header(title: String, left: float, right: float) -> void:
	var top: float = _content().position.y
	draw_string(get_theme_font(&"font", &"TitleLabel"), Vector2(left, top + 22), title, HORIZONTAL_ALIGNMENT_LEFT, right - left,
		get_theme_font_size(&"font_size", &"TitleLabel"), get_theme_color(&"text", &"UI"))
	draw_line(Vector2(left, top + 34), Vector2(right, top + 34), get_theme_color(&"rim", &"UI"))


func _draw_inventory(inventory: PlayerInventory, is_trunk: bool, hovered: Dictionary) -> void:
	for index in inventory.slot_count:
		var rect: Rect2 = slot_rect(is_trunk, index)
		var under_mouse: bool = not hovered.is_empty() and hovered.trunk == is_trunk and hovered.index == index
		var dragged: bool = _drag_source == index and _drag_trunk == is_trunk
		var look: StringName = &"SlotPanel"
		if under_mouse and not dragged and (_drag_source >= 0 or inventory.item_at(index) != null):
			look = &"SlotTargetPanel"
		elif index == inventory.selected and not is_trunk:
			look = &"SlotSelectedPanel"
		draw_style_box(get_theme_stylebox(&"panel", look), rect)
		UiKit.draw_slot_content(self, rect, inventory, index)
		if dragged:
			draw_rect(rect.grow(-2.0), Color(get_theme_color(&"dark", &"UI"), 0.6))


## The item on its way, under the cursor, with the amount that moves.
func _draw_dragged() -> void:
	var inventory: PlayerInventory = trunk.inventory if _drag_trunk else player_inventory
	var item: ItemDefinition = inventory.item_at(_drag_source)
	if item == null:
		return
	var side: float = get_theme_constant(&"slot_icon", &"UI")
	var rect := Rect2(_mouse - Vector2(side, side) * 0.5, Vector2(side, side))
	if item.icon != null:
		draw_texture_rect(item.icon, rect, false, Color(1, 1, 1, 0.85))
	var count: int = inventory.count_at(_drag_source)
	if count > 1:
		UiKit.draw_count(self, rect.grow(6.0), ceili(count / 2.0) if _drag_half else count)


func _get_tooltip(at_position: Vector2) -> String:
	var hit: Dictionary = _slot_at(at_position)
	if hit.is_empty() or _drag_source >= 0:
		return ""
	var inventory: PlayerInventory = trunk.inventory if hit.trunk else player_inventory
	var item: ItemDefinition = inventory.item_at(hit.index)
	if item == null:
		return ""
	var state: Dictionary = inventory.state_at(hit.index)
	return UiKit.tooltip(item.item_name, UiKit.condition_of(item, state), UiKit.value_text(item, state))


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed(&"quit_game"):
		get_viewport().set_input_as_handled()
		close_requested.emit()


func _gui_input(event: InputEvent) -> void:
	if not is_open or not is_instance_valid(trunk):
		return
	if event is InputEventMouse:
		_mouse = (event as InputEventMouse).position
		queue_redraw()
	if not event is InputEventMouseButton:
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
			accept_event()
			return
		_drag_source = int(hit.index)
		_drag_trunk = hit.trunk
		_drag_half = button == MOUSE_BUTTON_RIGHT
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
		accept_event()


func _slot_at(at: Vector2) -> Dictionary:
	if player_inventory == null or not is_instance_valid(trunk):
		return {}
	for is_trunk: bool in [false, true]:
		for index in (trunk.inventory if is_trunk else player_inventory).slot_count:
			if slot_rect(is_trunk, index).has_point(at):
				return {"trunk": is_trunk, "index": index}
	return {}
