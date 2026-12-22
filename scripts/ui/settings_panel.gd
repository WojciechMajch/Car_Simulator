class_name SettingsPanel
extends PanelContainer
## Settings of the main menu. Every change applies and saves at once.

signal closed

const ROW_HEIGHT: float = 28.0

var is_open: bool = false

## Setting -> its HSlider or CheckButton.
var _controls: Dictionary = {}


func _ready() -> void:
	hide()
	custom_minimum_size.x = 584.0
	var rows := UiKit.box(true, 10)
	add_child(rows)
	rows.add_child(UiKit.label("Settings", &"TitleLabel"))
	rows.add_child(HSeparator.new())
	rows.add_child(UiKit.label("Sound", &"HeaderLabel"))
	rows.add_child(_slider("Master volume", &"master_volume"))
	rows.add_child(_slider("Engine volume", &"engine_volume"))
	rows.add_child(HSeparator.new())
	rows.add_child(UiKit.label("Display", &"HeaderLabel"))
	rows.add_child(_switch("Fullscreen", &"fullscreen"))
	rows.add_child(_switch("VSync", &"vsync"))
	rows.add_child(_slider("Render scale", &"render_scale"))
	rows.add_child(HSeparator.new())
	rows.add_child(UiKit.label("Controls", &"HeaderLabel"))
	rows.add_child(_slider("Mouse sensitivity", &"mouse_sensitivity"))
	rows.add_child(HSeparator.new())
	var footer := UiKit.box(false, 8)
	var reset := Button.new()
	reset.text = "Reset to defaults"
	reset.pressed.connect(func() -> void:
		GameSettings.reset(get_window())
		_show_values())
	footer.add_child(reset)
	var close_row := UiKit.close_row(close)
	close_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(close_row)
	rows.add_child(footer)


func open() -> void:
	is_open = true
	_show_values()
	UiKit.fade(self, true)
	(_controls[&"master_volume"] as Control).grab_focus()


func close() -> void:
	is_open = false
	UiKit.fade(self, false)
	closed.emit()


## Puts the current settings on the controls without changing them again.
func _show_values() -> void:
	for key: StringName in _controls:
		var control: Control = _controls[key]
		if control is Range:
			(control as Range).set_value_no_signal(GameSettings.values[key])
		else:
			(control as CheckButton).set_pressed_no_signal(GameSettings.values[key])
		_show_text(key)


func _show_text(key: StringName) -> void:
	var value: Variant = GameSettings.values[key]
	var text: String = ("On" if value else "Off") if value is bool else "%d%%" % value
	((_controls[key] as Control).get_meta(&"value_label") as Label).text = text


func _slider(text: String, key: StringName) -> BoxContainer:
	var slider := HSlider.new()
	var limits: Vector2i = GameSettings.LIMITS[key]
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = 5
	slider.custom_minimum_size.x = 260.0
	slider.value_changed.connect(func(value: float) -> void: _change(key, int(value)))
	return _row(text, key, slider)


func _switch(text: String, key: StringName) -> BoxContainer:
	var switch := CheckButton.new()
	switch.toggled.connect(func(on: bool) -> void: _change(key, on))
	return _row(text, key, switch)


func _change(key: StringName, value: Variant) -> void:
	GameSettings.change(key, value, get_window())
	_show_text(key)


func _row(text: String, key: StringName, control: Control) -> BoxContainer:
	var row := UiKit.box(false, 16)
	row.custom_minimum_size.y = ROW_HEIGHT
	var title := UiKit.label(text)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	var value := UiKit.label("")
	value.custom_minimum_size.x = 48.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	control.set_meta(&"value_label", value)
	_controls[key] = control
	return row
