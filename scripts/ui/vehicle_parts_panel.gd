class_name VehiclePartsPanel
extends Control
## Engine part list shown while the player stands at an open hood (or service
## point): engine temperature, every slot with its condition bar or MISSING;
## the aimed slot is marked. Hovering or clicking a row (with a visible cursor)
## puts that slot in `focused`, which the engine bay highlights.

const ROW: float = 22.0
const WIDTH: float = 260.0
const HEADER: float = 62.0

var state: VehiclePartsState
var aimed: StringName = &""
## Slot picked with the mouse: hovered, or pinned by a click.
var focused: StringName = &""
var _hovered: StringName = &""
var _pinned: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func show_state(value: VehiclePartsState, aimed_slot: StringName) -> void:
	if not is_instance_valid(value):
		value = null
	if value != state:
		if is_instance_valid(state) and state.changed.is_connected(_on_changed):
			state.changed.disconnect(_on_changed)
		state = value
		_hovered = &""
		_pinned = &""
		if state != null:
			state.changed.connect(_on_changed)
	aimed = aimed_slot
	focused = _hovered if not _hovered.is_empty() else _pinned
	visible = state != null
	if visible:
		size = Vector2(WIDTH, HEADER + 8.0 + state.get_slots().size() * ROW)
		var area: Vector2 = get_parent_area_size()
		position = Vector2(area.x - WIDTH - 24.0, maxf(8.0, (area.y - size.y) * 0.5))
		queue_redraw()


## The slot under a point in the panel, or "".
func slot_at(point: Vector2) -> StringName:
	if state == null or point.x < 0.0 or point.x > size.x:
		return &""
	var index: int = floori((point.y - HEADER) / ROW)
	var slots: Array[VehiclePartSlot] = state.get_slots()
	return slots[index].id if index >= 0 and index < slots.size() else &""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hovered = slot_at((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var clicked: StringName = slot_at((event as InputEventMouseButton).position)
		_pinned = &"" if clicked == _pinned else clicked
		accept_event()
	focused = _hovered if not _hovered.is_empty() else _pinned
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hovered = &""
		focused = _pinned


func _on_changed(_id: StringName) -> void:
	queue_redraw()


func _process(_delta: float) -> void:
	if visible and state != null and state.temperature >= VehiclePartsState.HOT_TEMP:
		queue_redraw()


func _draw() -> void:
	if state == null:
		return
	var font: Font = get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.07, 0.86))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#737366"), false, 1.0)
	draw_string(font, Vector2(12, 22), "ENGINE PARTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#e0b17c"))
	_draw_temperature(font, Vector2(12, 46))
	var y: float = HEADER
	for slot: VehiclePartSlot in state.get_slots():
		var row := Rect2(Vector2(6, y), Vector2(WIDTH - 12, ROW - 2))
		if slot.id == focused:
			draw_rect(row, Color(0.55, 0.85, 1.0, 0.2))
		elif slot.id == aimed:
			draw_rect(row, Color(0.88, 0.69, 0.49, 0.18))
		draw_string(font, Vector2(12, y + 15), slot.get_display_name(), HORIZONTAL_ALIGNMENT_LEFT, 128, 13, Color("#e1d7bc"))
		var bar := Rect2(Vector2(146, y + 6), Vector2(66, 8))
		if state.has_part(slot.id):
			var condition: float = state.get_condition(slot.id)
			draw_rect(bar, Color(0.16, 0.17, 0.16))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * condition / 100.0, bar.size.y)), condition_color(condition))
			draw_string(font, Vector2(218, y + 15), "%d%%" % roundi(condition), HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				condition_color(condition) if condition < VehiclePartsRig.WORN_CONDITION else Color("#e1d7bc"))
		else:
			draw_string(font, Vector2(146, y + 15), "MISSING", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ff6a3d"))
		y += ROW


## Engine temperature; a warning symbol once it climbs above normal.
func _draw_temperature(font: Font, at: Vector2) -> void:
	var temperature: float = state.temperature
	var hot: bool = temperature >= VehiclePartsState.HOT_TEMP
	var critical: bool = temperature >= VehiclePartsState.OVERHEAT_TEMP or state.is_overheated()
	var color := Color("#a7bac8")
	if critical:
		color = Color("#ff754e")
	elif hot:
		color = Color("#ffc178")
	if critical and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.3:
		color = color.darkened(0.45)
	var text: String = "Engine %d°C" % roundi(temperature)
	if hot:
		draw_line(at + Vector2(5, -12), at + Vector2(5, -1), color, 2.5, true)
		draw_circle(at + Vector2(5, 1), 3.5, color, true, -1.0, true)
		draw_line(at + Vector2(9, -10), at + Vector2(12, -10), color, 1.5, true)
		draw_line(at + Vector2(9, -6), at + Vector2(12, -6), color, 1.5, true)
		text = ("OVERHEATED %d°C" if critical else "HOT %d°C") % roundi(temperature)
	draw_string(font, at + Vector2(20 if hot else 0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)


static func condition_color(condition: float) -> Color:
	if condition < VehiclePartsRig.BAD_CONDITION:
		return Color("#ff5a3d")
	if condition < VehiclePartsRig.WORN_CONDITION:
		return Color("#ffc23d")
	if condition >= 70.0:
		return Color("#9cc27a")
	return Color("#d9c27a")
