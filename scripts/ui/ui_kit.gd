class_name UiKit
extends RefCounted
## Small building blocks shared by the HUD: themed panels, labels, keycaps and
## icons. Nothing here takes mouse input. Look and sizes come from
## resources/ui/game_theme.tres (see "UI" in docs/ART_STYLE.md).

const SHORT_KEYS := {"Escape": "Esc", "Control": "Ctrl", "Delete": "Del", "Insert": "Ins"}


static func panel(type: StringName) -> PanelContainer:
	var result := PanelContainer.new()
	result.theme_type_variation = type
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func box(vertical: bool, gap: int) -> BoxContainer:
	var result: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	result.add_theme_constant_override(&"separation", gap)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func label(text: String, type: StringName = &"") -> Label:
	var result := Label.new()
	result.text = text
	result.theme_type_variation = type
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return result


static func keycap(key: String) -> PanelContainer:
	var cap := panel(&"KeycapPanel")
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var text := label(key, &"KeycapLabel")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.custom_minimum_size.x = 10.0
	cap.add_child(text)
	return cap


## A round sign: "$", "i", "!" or "×" on a theme colour.
static func badge(sign: String, color: StringName) -> Control:
	var result := Control.new()
	result.custom_minimum_size = Vector2(20, 20)
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.draw.connect(func() -> void:
		result.draw_circle(Vector2(10, 10), 10, result.get_theme_color(color, &"UI"), true, -1, true)
		var font: Font = result.get_theme_font(&"font", &"TitleLabel")
		var width: float = font.get_string_size(sign, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		result.draw_string(font, Vector2(10 - width / 2, 15), sign, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
			result.get_theme_color(&"dark", &"UI")))
	return result


## Theme colour name for a part condition in %, the same limits as the 3D parts.
static func condition_color(condition: float) -> StringName:
	if condition < VehiclePartsRig.BAD_CONDITION:
		return &"error"
	return &"warning" if condition < VehiclePartsRig.WORN_CONDITION else &"good"


## What to print on the keycap of an input action, read from the InputMap and
## the player's keyboard layout. Empty when nothing is bound.
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return _key_text(event)
		if event is InputEventMouseButton:
			match (event as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: return "LMB"
				MOUSE_BUTTON_RIGHT: return "RMB"
				MOUSE_BUTTON_MIDDLE: return "MMB"
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: return "Wheel"
				var other: return "Mouse %d" % other
		# shortcut: gamepad bindings are not shown, add them with gamepad support.
	return ""


static func _key_text(event: InputEventKey) -> String:
	var code: Key = event.keycode
	if code == KEY_NONE:
		code = event.physical_keycode
		if DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_label_from_physical(code)
	var modifiers := ""
	if event.ctrl_pressed and code != KEY_CTRL:
		modifiers += "Ctrl+"
	if event.alt_pressed and code != KEY_ALT:
		modifiers += "Alt+"
	if event.shift_pressed and code != KEY_SHIFT:
		modifiers += "Shift+"
	var text: String = OS.get_keycode_string(code)
	return modifiers + String(SHORT_KEYS.get(text, text))
