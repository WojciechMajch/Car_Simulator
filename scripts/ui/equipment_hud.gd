class_name EquipmentHud
extends Control
## On-foot HUD: hotbar, status of the held item and the crosshair.

const LIFT: float = 6.0

var inventory: PlayerInventory
var item_status: String
## The crosshair is on something the player can use.
var on_target: bool = false
## 1 while aiming down the sights: the weapon replaces the crosshair.
var aim_weight: float = 0.0
## Where the selection frame is, in slots; glides to the selected one.
var _cursor: float = 0.0
var _dot: float = 2.5


func _process(delta: float) -> void:
	if inventory == null:
		return
	var blend: float = 1.0 - exp(-18.0 * delta)
	_cursor = lerpf(_cursor, inventory.selected, blend)
	_dot = lerpf(_dot, 4.5 if on_target else 2.5, blend)


func _draw() -> void:
	if inventory == null:
		return
	var center: Vector2 = size * 0.5
	var visible_part: float = 1.0 - aim_weight
	draw_circle(center, _dot + 1.5, Color(_ui(&"dark"), 0.7 * visible_part), true, -1, true)
	draw_circle(center, _dot, Color(_ui(&"text"), visible_part), true, -1, true)

	var side: float = get_theme_constant(&"slot", &"UI")
	var step: float = side + get_theme_constant(&"gap", &"UI")
	var margin: float = get_theme_constant(&"margin", &"UI")
	var start := Vector2((size.x - step * PlayerInventory.SLOT_COUNT + step - side) * 0.5, size.y - side - margin)
	for i in PlayerInventory.SLOT_COUNT:
		draw_style_box(_box(&"SlotPanel"), Rect2(start + Vector2(i * step, -_lift(i)), Vector2(side, side)))
	draw_style_box(_box(&"SlotSelectedPanel"), Rect2(start + Vector2(_cursor * step, -LIFT), Vector2(side, side)))
	for i in PlayerInventory.SLOT_COUNT:
		_draw_content(i, Rect2(start + Vector2(i * step, -_lift(i)), Vector2(side, side)))

	if not item_status.is_empty():
		var font: Font = get_theme_font(&"font", &"HudLabel")
		var font_size: int = get_theme_font_size(&"font_size", &"HudLabel")
		var width: float = font.get_string_size(item_status, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var chip := Rect2(size.x - margin - width - 24.0, size.y - margin - 34.0, width + 24.0, 34.0)
		draw_style_box(_box(&"ChipPanel"), chip)
		draw_string(font, chip.position + Vector2(12, 23), item_status, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _ui(&"text"))


func _lift(slot: int) -> float:
	return LIFT * maxf(0.0, 1.0 - absf(_cursor - slot))


func _draw_content(slot: int, rect: Rect2) -> void:
	var item: ItemDefinition = inventory.item_at(slot)
	if item != null and item.icon != null:
		draw_texture_rect(item.icon, rect.grow((get_theme_constant(&"slot_icon", &"UI") - rect.size.x) * 0.5), false)
	var font: Font = get_theme_font(&"font", &"HintLabel")
	draw_string_outline(font, rect.position + Vector2(7, 16), str(slot + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, _ui(&"dark"))
	draw_string(font, rect.position + Vector2(7, 16), str(slot + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
		_ui(&"accent") if slot == inventory.selected else _ui(&"muted"))
	var count: int = inventory.count_at(slot)
	if count > 1:
		draw_count(self, get_theme_font(&"font", &"HudLabel"), rect, count)
	var state: Dictionary = inventory.state_at(slot)
	if item is EngineDefinition or (item != null and state.has("condition")):
		var condition: float = ((item as EngineDefinition).condition(state) * 100.0 if item is EngineDefinition
			else float(state["condition"]))
		var bar := Rect2(rect.position + Vector2(7, rect.size.y - 11), Vector2(rect.size.x - 14, 5))
		draw_rect(bar, _ui(&"dark"))
		draw_rect(Rect2(bar.position + Vector2.ONE, Vector2((bar.size.x - 2) * clampf(condition / 100.0, 0.0, 1.0), 3)),
			_ui(UiKit.condition_color(condition)))


func _ui(key: StringName) -> Color:
	return get_theme_color(key, &"UI")


func _box(type: StringName) -> StyleBox:
	return get_theme_stylebox(&"panel", type)


## The stack count in a slot's lower right corner (shared with the trunk panel).
static func draw_count(canvas: Control, font: Font, rect: Rect2, count: int) -> void:
	var text: String = str(count)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var at := Vector2(rect.end.x - width - 6.0, rect.end.y - 7.0)
	canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, canvas.get_theme_color(&"dark", &"UI"))
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, canvas.get_theme_color(&"text", &"UI"))
