class_name GameSettings
extends RefCounted
## The player's settings: loaded, checked, applied and saved in one place. The
## main menu applies them before the game starts, so island.tscn run on its own
## (editor, tests, tools) always has the defaults.

const TITLE: String = "M Dead Miles"
const SECTION: String = "settings"
const DEFAULTS: Dictionary = {
	&"master_volume": 100, &"engine_volume": 100,
	&"fullscreen": false, &"vsync": true, &"render_scale": 100,
	&"mouse_sensitivity": 100,
}
## Lowest and highest value of the numbers, in percent.
const LIMITS: Dictionary = {
	&"master_volume": Vector2i(0, 100), &"engine_volume": Vector2i(0, 100),
	&"render_scale": Vector2i(50, 100), &"mouse_sensitivity": Vector2i(25, 200),
}

static var save_path: String = "" if DisplayServer.get_name() == "headless" else "user://settings.cfg"
static var values: Dictionary = DEFAULTS.duplicate()


## Reads the saved settings. Anything missing or broken keeps its default.
static func load_saved() -> void:
	values = DEFAULTS.duplicate()
	var config := ConfigFile.new()
	if save_path.is_empty() or config.load(save_path) != OK:
		return
	for key: StringName in DEFAULTS:
		var value: Variant = config.get_value(SECTION, key, DEFAULTS[key])
		if typeof(value) == typeof(DEFAULTS[key]):
			values[key] = _checked(key, value)


static func change(key: StringName, value: Variant, window: Window) -> void:
	values[key] = _checked(key, value)
	apply(window)
	_save()


static func reset(window: Window) -> void:
	values = DEFAULTS.duplicate()
	apply(window)
	_save()


static func apply(window: Window) -> void:
	_set_volume(&"Master", values[&"master_volume"])
	_set_volume(&"Engine", values[&"engine_volume"])
	window.scaling_3d_scale = values[&"render_scale"] / 100.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values[&"vsync"] else DisplayServer.VSYNC_DISABLED)
	var is_full: bool = window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	# Only on a change, so a maximized window stays maximized.
	if is_full != values[&"fullscreen"]:
		window.mode = Window.MODE_FULLSCREEN if values[&"fullscreen"] else Window.MODE_WINDOWED


## Scales the mouse of every camera in a game scene that is about to start.
static func apply_to_cameras(game: Node) -> void:
	for camera: Node in game.find_children("*", "Camera3D", true, false):
		if &"mouse_sensitivity" in camera:
			camera.set(&"mouse_sensitivity", camera.get(&"mouse_sensitivity") * values[&"mouse_sensitivity"] / 100.0)


static func _checked(key: StringName, value: Variant) -> Variant:
	if LIMITS.has(key):
		var limits: Vector2i = LIMITS[key]
		return clampi(value, limits.x, limits.y)
	return value


static func _set_volume(bus: StringName, percent: int) -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), percent / 100.0)


static func _save() -> void:
	if save_path.is_empty():
		return
	var config := ConfigFile.new()
	for key: StringName in values:
		config.set_value(SECTION, key, values[key])
	var error: Error = config.save(save_path)
	if error != OK:
		push_warning("GameSettings: could not save %s: %s" % [save_path, error_string(error)])
