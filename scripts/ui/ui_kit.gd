class_name UiKit
extends RefCounted
## Small building blocks shared by the HUD and the menus: themed panels, labels,
## keycaps, icons, slots, tooltips and the fade. Look and sizes come from
## resources/ui/game_theme.tres (see "UI" in docs/ART_STYLE.md).

const SHADE_ALPHA: float = 0.45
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


## Condition of an item in %, or -1 when it has none.
static func condition_of(item: ItemDefinition, state: Dictionary) -> float:
	if item is EngineDefinition:
		return (item as EngineDefinition).condition(state) * 100.0
	return float(state["condition"]) if item != null and state.has("condition") else -1.0


## Tooltip text: name, condition and price (left out when below 0 or empty).
static func tooltip(title: String, condition: float = -1.0, price: String = "") -> String:
	var lines: PackedStringArray = [title]
	if condition >= 0.0:
		lines.append("Condition %d%%" % roundi(condition))
	if not price.is_empty():
		lines.append(price)
	return "\n".join(lines)


## List price of an item in `state`, for places without a buyer at hand.
static func value_text(item: ItemDefinition, state: Dictionary) -> String:
	var worth: int = roundi(item.sell_price * item.price_factor(state))
	return "Worth about %s" % PlayerWallet.format(worth) if worth > 0 else "Cannot be sold"


static func draw_condition(canvas: Control, bar: Rect2, condition: float) -> void:
	canvas.draw_rect(bar, canvas.get_theme_color(&"dark", &"UI"))
	canvas.draw_rect(Rect2(bar.position + Vector2.ONE, Vector2((bar.size.x - 2) * clampf(condition / 100.0, 0.0, 1.0),
		bar.size.y - 2)), canvas.get_theme_color(condition_color(condition), &"UI"))


## What lies in an inventory slot: icon, condition bar and stack count.
static func draw_slot_content(canvas: Control, rect: Rect2, inventory: PlayerInventory, slot: int) -> void:
	var item: ItemDefinition = inventory.item_at(slot)
	if item == null:
		return
	if item.icon != null:
		canvas.draw_texture_rect(item.icon, rect.grow((canvas.get_theme_constant(&"slot_icon", &"UI") - rect.size.x) * 0.5), false)
	if inventory.count_at(slot) > 1:
		draw_count(canvas, rect, inventory.count_at(slot))
	var condition: float = condition_of(item, inventory.state_at(slot))
	if condition >= 0.0:
		draw_condition(canvas, Rect2(rect.position + Vector2(7, rect.size.y - 11), Vector2(rect.size.x - 14, 5)), condition)


## The stack count in a slot's lower right corner.
static func draw_count(canvas: Control, rect: Rect2, count: int) -> void:
	var font: Font = canvas.get_theme_font(&"font", &"HudLabel")
	var text: String = str(count)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var at := Vector2(rect.end.x - width - 6.0, rect.end.y - 7.0)
	canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, canvas.get_theme_color(&"dark", &"UI"))
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, canvas.get_theme_color(&"text", &"UI"))


static func icon(texture: Texture2D, side: float) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.custom_minimum_size = Vector2(side, side)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Darkens the world behind a menu.
static func shade() -> ColorRect:
	var result := ColorRect.new()
	result.color = Color(ThemeDB.get_project_theme().get_color(&"dark", &"UI"), SHADE_ALPHA)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return result


## Bottom right of every menu: [Esc] and the Close button.
static func close_row(close: Callable) -> BoxContainer:
	var row := box(false, 8)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(keycap(key_name(&"quit_game")))
	var button := Button.new()
	button.text = "Close"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(close)
	row.add_child(button)
	return row


## Opens or closes a menu with a short fade. A closing one takes no more clicks
## and is hidden at the end, so ask its `is_open`, not `visible`.
static func fade(menu: Control, open: bool) -> void:
	if menu.has_meta(&"fade"):
		(menu.get_meta(&"fade") as Tween).kill()
	menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if open else Control.MOUSE_BEHAVIOR_DISABLED
	if open and not menu.visible:
		menu.modulate.a = 0.0
		menu.show()
	var tween: Tween = menu.create_tween()
	menu.set_meta(&"fade", tween)
	tween.tween_property(menu, "modulate:a", 1.0 if open else 0.0, 0.12)
	if not open:
		tween.tween_callback(menu.hide)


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
