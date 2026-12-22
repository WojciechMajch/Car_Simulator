class_name MessageToasts
extends Label
## Short messages at the top centre. `text` holds the latest one (invisible,
## for game code); every message shows as its own toast that fades in and out.
## Toasts stack, the kind (info, warning, error) sets stripe and sign.

const MAX_TOASTS: int = 4
const SIGNS := {"info": "i", "warning": "!", "error": "×"}

# shortcut: the kind is read from the wording, pass it along with show_message
# once messages get translated.
static var _error_pattern := RegEx.create_from_string("(?i)not enough|could not|cannot|not your|does not fit|takes no")
static var _info_pattern := RegEx.create_from_string(
	"^(Found|Bought|Sold|Removed|Installed|Pulled|Collected|Walk up)\\b")

var _stack: BoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	self_modulate.a = 0.0
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_stack = UiKit.box(true, 6)
	add_child(_stack)
	_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stack.offset_top = get_theme_constant(&"margin", &"UI")
	_stack.offset_bottom = _stack.offset_top


static func kind_of(message: String) -> String:
	if _error_pattern.search(message) != null:
		return "error"
	return "info" if _info_pattern.search(message) != null else "warning"


## Shows `message` for `seconds`. One that is still up starts over instead of
## stacking on itself.
func push(message: String, seconds: float) -> void:
	for old: Node in _stack.get_children():
		if old.get_meta(&"message") == message:
			_drop(old)
	while _stack.get_child_count() >= MAX_TOASTS:
		_drop(_stack.get_child(0))
	var kind: String = kind_of(message)
	var toast := UiKit.panel("Toast%sPanel" % kind.capitalize())
	toast.set_meta(&"message", message)
	toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var line := UiKit.box(false, 10)
	line.add_child(UiKit.badge(SIGNS[kind], kind))
	line.add_child(UiKit.label(message))
	toast.add_child(line)
	_stack.add_child(toast)
	toast.modulate.a = 0.0
	var fade: Tween = toast.create_tween()
	fade.tween_property(toast, "modulate:a", 1.0, 0.15)
	fade.tween_interval(seconds)
	fade.tween_property(toast, "modulate:a", 0.0, 0.35)
	fade.tween_callback(toast.queue_free)


func _drop(toast: Node) -> void:
	_stack.remove_child(toast)
	toast.queue_free()
