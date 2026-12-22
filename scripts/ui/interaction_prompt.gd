class_name InteractionPrompt
extends Label
## Interaction prompts below the crosshair: a keycap and what it does.
##
## Game code only sets `text` as before ("Hold F to remove Radiator (68%)");
## the raw text stays invisible and is laid out as chips here:
## "    ·    " and line breaks start a new row, " · " adds a remark.
## While a key is held, `set_hold` fills a ring around its keycap.

const BELOW_CROSSHAIR: float = 28.0
const RING: float = 42.0
## The keys written in the texts, and the input action that really binds them.
const ACTIONS := {"F": &"interact", "E": &"trunk_interact", "T": &"tow_vehicle"}

static var _key_pattern := RegEx.create_from_string(
	"^(Press |Hold )?(?:\\[(\\w+)\\] |(Shift \\+ E|Q / R|Left click|Esc|[A-Z])(?:  | to | for ))(.+)$")
static var _detail_pattern := RegEx.create_from_string("^(.+) \\((\\d+(?:%|s))\\)$")
static var _gap_pattern := RegEx.create_from_string("\\s{3,}")

var _shown: String = ""
var _rows: BoxContainer
var _keys: PackedStringArray = []
var _hold: Dictionary[String, float] = {}
var _rings: Dictionary[String, Control] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	self_modulate.a = 0.0
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END
	offset_top = BELOW_CROSSHAIR
	offset_bottom = BELOW_CROSSHAIR
	_rows = UiKit.box(true, 6)
	add_child(_rows)
	_rows.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_rows.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _process(_delta: float) -> void:
	if visible and text != _shown:
		_rebuild()


## Whether `key`, as written in the text, is offered right now.
func offers(key: String) -> bool:
	if not visible:
		return false
	if text != _shown:
		_rebuild()
	return _keys.has(key)


## Fills the ring around `key` (0..1); 0 shows it empty.
func set_hold(key: String, progress: float) -> void:
	if is_equal_approx(_hold.get(key, 0.0), progress):
		return
	_hold[key] = progress
	if _rings.has(key):
		_rings[key].queue_redraw()


## Splits a prompt text into rows of chips:
## {"key": as written or "", "hold": bool, "action": String, "detail": String}.
static func parse(value: String) -> Array[Array]:
	var rows: Array[Array] = []
	for line: String in value.replace("    ·    ", "\n").split("\n", false):
		var row: Array = []
		var plain: PackedStringArray = []
		for part: String in line.split(" · ", false):
			for piece: String in _gap_pattern.sub(part.strip_edges(), "\n", true).split("\n", false):
				var found: RegExMatch = _key_pattern.search(piece)
				if found != null:
					var action: String = found.get_string(4)
					var detail: RegExMatch = _detail_pattern.search(action)
					if detail != null:
						action = detail.get_string(1)
					row.append({
						"key": found.get_string(2) + found.get_string(3),
						"hold": found.get_string(1) == "Hold ",
						"action": action.left(1).to_upper() + action.substr(1),
						"detail": detail.get_string(2) if detail != null else "",
					})
				elif row.is_empty():
					plain.append(piece)
				else:
					row[-1]["detail"] = "  ·  ".join([row[-1]["detail"], piece]).trim_prefix("  ·  ")
		if not plain.is_empty():
			row.push_front({"key": "", "hold": false, "action": "  ·  ".join(plain), "detail": ""})
		rows.append(row)
	return rows


func _rebuild() -> void:
	_shown = text
	_keys.clear()
	_rings.clear()
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for row: Array in parse(text):
		var line := UiKit.box(false, 6)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		for chip: Dictionary in row:
			line.add_child(_chip(chip))
		_rows.add_child(line)


func _chip(chip: Dictionary) -> Control:
	var result := UiKit.panel(&"ChipPanel")
	var line := UiKit.box(false, 10)
	result.add_child(line)
	var key: String = chip["key"]
	if not key.is_empty():
		_keys.append(key)
		if chip["hold"]:
			line.add_child(_ring(key))
		else:
			for cap: String in _caps(key):
				line.add_child(UiKit.keycap(cap))
	line.add_child(UiKit.label(chip["action"]))
	var detail: String = chip["detail"]
	if chip["hold"]:
		detail = "hold" if detail.is_empty() else "hold  ·  " + detail
	if not detail.is_empty():
		line.add_child(UiKit.label(detail, &"HintLabel"))
	return result


## The keycaps for a key as written; bound actions show their current key.
func _caps(key: String) -> PackedStringArray:
	if key == "Left click":
		return ["LMB"]
	var caps: PackedStringArray = []
	for part: String in key.replace(" + ", " / ").split(" / "):
		var bound: String = UiKit.key_name(ACTIONS[part]) if ACTIONS.has(part) else part
		caps.append(bound if not bound.is_empty() else part)
	return caps


func _ring(key: String) -> Control:
	var ring := CenterContainer.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_child(UiKit.keycap(_caps(key)[0]))
	ring.custom_minimum_size = Vector2(RING, RING)
	ring.draw.connect(func() -> void:
		var middle: Vector2 = ring.size * 0.5
		var radius: float = RING * 0.5 - 2.5
		ring.draw_arc(middle, radius, 0, TAU, 48, Color(get_theme_color(&"text", &"UI"), 0.2), 4, true)
		var progress: float = _hold.get(key, 0.0)
		if progress > 0.0:
			ring.draw_arc(middle, radius, -PI / 2, -PI / 2 + TAU * minf(progress, 1.0), 48,
				get_theme_color(&"accent", &"UI"), 4, true))
	_rings[key] = ring
	return ring
