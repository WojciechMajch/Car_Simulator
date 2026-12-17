class_name VehiclePartsPanel
extends Control
## Engine part list shown while the player stands at an open hood: every slot
## with its condition bar, or MISSING; the aimed slot is marked.

const ROW: float = 24.0
const WIDTH: float = 250.0

var state: VehiclePartsState
var aimed: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	hide()


func show_state(value: VehiclePartsState, aimed_slot: StringName) -> void:
	if not is_instance_valid(value):
		value = null
	if value != state:
		if is_instance_valid(state) and state.changed.is_connected(_on_changed):
			state.changed.disconnect(_on_changed)
		state = value
		if state != null:
			state.changed.connect(_on_changed)
	aimed = aimed_slot
	visible = state != null
	if visible:
		var rows: int = state.get_slots().size()
		size = Vector2(WIDTH, 44.0 + rows * ROW)
		position = Vector2(get_parent_area_size().x - WIDTH - 24.0, (get_parent_area_size().y - size.y) * 0.5)
		queue_redraw()


func _on_changed(_id: StringName) -> void:
	queue_redraw()


func _draw() -> void:
	if state == null:
		return
	var font: Font = get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.07, 0.86))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#737366"), false, 1.0)
	draw_string(font, Vector2(12, 24), "ENGINE PARTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#e0b17c"))
	var y: float = 40.0
	for slot: VehiclePartSlot in state.get_slots():
		var row := Rect2(Vector2(6, y), Vector2(WIDTH - 12, ROW - 2))
		if slot.id == aimed:
			draw_rect(row, Color(0.88, 0.69, 0.49, 0.18))
		draw_string(font, Vector2(12, y + 16), slot.get_display_name(), HORIZONTAL_ALIGNMENT_LEFT, 120, 13, Color("#e1d7bc"))
		var bar := Rect2(Vector2(140, y + 6), Vector2(70, 9))
		if state.has_part(slot.id):
			var condition: float = state.get_condition(slot.id)
			draw_rect(bar, Color(0.16, 0.17, 0.16))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * condition / 100.0, bar.size.y)), condition_color(condition))
			draw_string(font, Vector2(216, y + 16), "%d%%" % roundi(condition), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#e1d7bc"))
		else:
			draw_string(font, Vector2(140, y + 16), "MISSING", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#e8836b"))
		y += ROW


static func condition_color(condition: float) -> Color:
	if condition >= 70.0:
		return Color("#9cc27a")
	if condition >= 35.0:
		return Color("#e0b14c")
	return Color("#e0674c")
