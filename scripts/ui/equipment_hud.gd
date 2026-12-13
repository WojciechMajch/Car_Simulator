class_name EquipmentHud
extends Control

var inventory: PlayerInventory
var rounds: int = -1
var capacity: int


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
		var item: ItemDefinition = inventory.items[i]
		if item != null and item.icon != null:
			draw_texture_rect(item.icon, rect.grow(-9.0), false)
	if rounds >= 0:
		var text: String = "%d / %d" % [rounds, capacity]
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		draw_string(font, Vector2(size.x - width - 25.0, size.y - 26.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#e6d9bb"))
