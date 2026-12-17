class_name EquipmentHud
extends Control

var inventory: PlayerInventory
var item_status: String


func _draw() -> void:
	if inventory == null:
		return

	var slot_size: float = minf(59.0, (size.x - 42.0) / 5.0)
	var start: float = (size.x - (slot_size + 5.0) * 5.0 + 5.0) * 0.5
	var font: Font = get_theme_default_font()
	for i in PlayerInventory.SLOT_COUNT:
		var rect := Rect2(start + i * (slot_size + 5.0), size.y - slot_size - 17.0, slot_size, slot_size)
		var selected: bool = i == inventory.selected
		draw_rect(rect, Color("#222520df") if selected else Color("#161918cf"))
		draw_rect(rect, Color("#e0b17c") if selected else Color("#737366"), false, 2.0 if selected else 1.0)
		draw_line(rect.position + Vector2(6, slot_size - 5), rect.end - Vector2(5, 5), Color("#302f27"))
		draw_string(font, rect.position + Vector2(5, 13), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#e1d7bc"))
		var item: ItemDefinition = inventory.item_at(i)
		if item != null and item.icon != null:
			draw_texture_rect(item.icon, rect.grow(-9.0), false)
		var count: int = inventory.count_at(i)
		if count > 1:
			draw_count(self, font, rect, count)
	if not item_status.is_empty():
		var width: float = font.get_string_size(item_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		draw_string(font, Vector2(size.x - width - 25.0, size.y - 26.0), item_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#e6d9bb"))


## The stack count in a slot's lower right corner (shared with the trunk panel).
static func draw_count(canvas: CanvasItem, font: Font, rect: Rect2, count: int) -> void:
	var text: String = "x%d" % count
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var at := Vector2(rect.end.x - width - 4.0, rect.end.y - 5.0)
	canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#11120f"))
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f2e6c8"))
