class_name VehiclePartsPanel
extends Control
## Engine part list shown while the player stands at an open hood (or service
## point): engine temperature, every slot with its condition bar or MISSING;
## the aimed slot is marked. Hovering or clicking a row (with a visible cursor)
## puts that slot in `focused`, which the engine bay highlights.

const ROW: float = 23.0
const WIDTH: float = 310.0
const HEADER: float = 74.0
const PADDING: float = 14.0
## Below the money in the corner.
const TOP: float = 96.0

var state: VehiclePartsState
var is_open: bool = false
## What is drawn: the last car, still there while the panel fades out.
var _shown: VehiclePartsState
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
	if (state != null) != is_open:
		is_open = state != null
		UiKit.fade(self, is_open)
	if is_open:
		_shown = state
		size = Vector2(WIDTH, HEADER + 10.0 + state.get_slots().size() * ROW)
		var area: Vector2 = get_parent_area_size()
		var margin: float = get_theme_constant(&"margin", &"UI")
		position = Vector2(area.x - WIDTH - margin, maxf(margin, minf(maxf(TOP, (area.y - size.y) * 0.5), area.y - size.y - margin)))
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


func _get_tooltip(at_position: Vector2) -> String:
	var id: StringName = slot_at(at_position)
	if id.is_empty():
		return ""
	var slot: VehiclePartSlot = state.get_slot(id)
	var fitted: bool = state.has_part(id)
	var condition: float = state.get_condition(id) if fitted else -1.0
	var worth: String = UiKit.value_text(slot.item, {"condition": condition} if fitted else {}) if slot.item != null else ""
	return UiKit.tooltip(slot.get_display_name() + ("" if fitted else " (missing)"), condition, worth)


func _draw() -> void:
	if not is_instance_valid(_shown):
		return
	var font: Font = get_theme_font(&"font", &"Label")
	draw_style_box(get_theme_stylebox(&"panel", &"PanelContainer"), Rect2(Vector2.ZERO, size))
	draw_string(get_theme_font(&"font", &"TitleLabel"), Vector2(PADDING, 32), "Engine parts", HORIZONTAL_ALIGNMENT_LEFT, -1,
		get_theme_font_size(&"font_size", &"TitleLabel"), _ui(&"text"))
	draw_line(Vector2(PADDING, 43), Vector2(size.x - PADDING, 43), _ui(&"rim"))
	_draw_temperature(font, Vector2(PADDING, 63))
	var y: float = HEADER
	for slot: VehiclePartSlot in _shown.get_slots():
		var row := Rect2(Vector2(6, y), Vector2(WIDTH - 12, ROW - 2))
		if slot.id == focused:
			draw_style_box(get_theme_stylebox(&"panel", &"SlotTargetPanel"), row)
		elif slot.id == aimed:
			draw_rect(row, Color(_ui(&"accent"), 0.2))
		if slot.item != null and slot.item.icon != null:
			draw_texture_rect(slot.item.icon, Rect2(PADDING, y + 1, 19, 19), false)
		draw_string(font, Vector2(PADDING + 26, y + 16), slot.get_display_name(), HORIZONTAL_ALIGNMENT_LEFT, 126, 14, _ui(&"text"))
		if _shown.has_part(slot.id):
			var condition: float = _shown.get_condition(slot.id)
			UiKit.draw_condition(self, Rect2(172, y + 7, 80, 7), condition)
			draw_string(font, Vector2(258, y + 16), "%d%%" % roundi(condition), HORIZONTAL_ALIGNMENT_RIGHT, WIDTH - PADDING - 258, 13, _ui(&"text"))
		else:
			draw_circle(Vector2(180, y + 10), 7, _ui(&"error"), true, -1.0, true)
			draw_string(get_theme_font(&"font", &"TitleLabel"), Vector2(178, y + 15), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _ui(&"dark"))
			draw_string(font, Vector2(193, y + 16), "Missing", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _ui(&"text"))
		y += ROW


## Engine temperature; a warning sign once it climbs above normal.
func _draw_temperature(font: Font, at: Vector2) -> void:
	var temperature: float = _shown.temperature
	if temperature < VehiclePartsState.HOT_TEMP:
		draw_string(font, at, "Engine %d°C" % roundi(temperature), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _ui(&"muted"))
		return
	var critical: bool = temperature >= VehiclePartsState.OVERHEAT_TEMP or _shown.is_overheated()
	var color: Color = _ui(&"error" if critical else &"warning")
	if critical and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.3:
		color = color.darkened(0.45)
	draw_line(at + Vector2(5, -12), at + Vector2(5, -1), color, 2.5, true)
	draw_circle(at + Vector2(5, 1), 3.5, color, true, -1.0, true)
	draw_line(at + Vector2(9, -10), at + Vector2(12, -10), color, 1.5, true)
	draw_line(at + Vector2(9, -6), at + Vector2(12, -6), color, 1.5, true)
	draw_string(font, at + Vector2(20, 0), ("Overheated %d°C" if critical else "Hot %d°C") % roundi(temperature),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _ui(&"text"))


func _ui(key: StringName) -> Color:
	return get_theme_color(key, &"UI")
