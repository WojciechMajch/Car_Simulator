extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_main_menu.gd
##
## Main menu and settings: load, check, apply, save and reset values, open and
## close the panel, and starting the game. No audio checks. Single player only.

const SAVE := "user://test_settings.cfg"

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", what)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func press_escape() -> void:
	var event: InputEvent = InputMap.action_get_events(&"quit_game")[0].duplicate()
	event.pressed = true
	root.push_input(event)
	await frames(2)


func run() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://main_menu.tscn", "the game starts in the menu")
	GameSettings.save_path = SAVE
	_test_file()
	await _test_menu()
	await _test_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Main menu test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_file() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	GameSettings.load_saved()
	check(GameSettings.values == GameSettings.DEFAULTS, "no file gives the defaults")
	var config := ConfigFile.new()
	config.set_value("settings", "render_scale", 0)
	config.set_value("settings", "master_volume", "loud")
	config.set_value("settings", "vsync", false)
	config.set_value("settings", "unknown", 1)
	config.save(SAVE)
	GameSettings.load_saved()
	check(GameSettings.values[&"render_scale"] == 50, "too low a value is clamped")
	check(GameSettings.values[&"master_volume"] == 100, "a wrong type keeps the default")
	check(GameSettings.values[&"vsync"] == false, "a good value is read")
	check(GameSettings.values.size() == GameSettings.DEFAULTS.size(), "unknown keys are ignored")
	GameSettings.reset(root)


func _test_menu() -> void:
	change_scene_to_file("res://main_menu.tscn")
	await frames(3)
	var menu := current_scene as MainMenu
	check(menu != null and not menu.settings.is_open, "menu opens without the settings")
	check(root.title == "M Dead Miles", "window title")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the mouse is free")
	menu.settings_button.pressed.emit()
	await frames(2)
	var panel: SettingsPanel = menu.settings
	check(panel.is_open and panel.visible, "settings open")
	var screen: Rect2 = menu.get_viewport_rect()
	check(screen.encloses(panel.get_global_rect()), "settings inside the screen %s" % panel.get_global_rect())
	check(screen.encloses(menu.quit_button.get_global_rect()), "buttons inside the screen")
	check(not panel.get_global_rect().intersects(menu.quit_button.get_global_rect()), "settings clear of the buttons")

	(panel._controls[&"master_volume"] as HSlider).value = 40
	(panel._controls[&"engine_volume"] as HSlider).value = 0
	(panel._controls[&"render_scale"] as HSlider).value = 75
	(panel._controls[&"mouse_sensitivity"] as HSlider).value = 150
	(panel._controls[&"vsync"] as CheckButton).button_pressed = false
	check(is_equal_approx(root.scaling_3d_scale, 0.75), "render scale applies")
	var saved: Dictionary = GameSettings.values.duplicate()
	GameSettings.load_saved()
	check(GameSettings.values == saved and saved[&"mouse_sensitivity"] == 150 and saved[&"vsync"] == false, "changes are saved")

	await press_escape()
	check(not panel.is_open, "Esc closes the settings")
	await press_escape()
	check(current_scene == menu, "Esc does not leave the menu")


func _test_game() -> void:
	var menu := current_scene as MainMenu
	var plain := (load(MainMenu.GAME) as PackedScene).instantiate()
	var game: Node = menu.create_game()
	(game.get_node(^"Construction") as Construction).persistence = false
	var scaled: int = 0
	for camera: Node in plain.find_children("*", "Camera3D", true, false):
		if &"mouse_sensitivity" in camera:
			var other: Node = game.get_node(plain.get_path_to(camera))
			check(is_equal_approx(other.mouse_sensitivity, camera.mouse_sensitivity * 1.5), "mouse of %s" % plain.get_path_to(camera))
			scaled += 1
	check(scaled >= 9, "walking camera and every car camera (%d)" % scaled)
	plain.free()
	change_scene_to_node(game)
	await frames(10)
	check(current_scene == game, "the game replaces the menu")
	check(is_equal_approx(root.scaling_3d_scale, 0.75), "settings stay in the game")
	check(root.msaa_2d == Viewport.MSAA_DISABLED, "the game keeps its own antialiasing")
	GameSettings.reset(root)
	check(GameSettings.values == GameSettings.DEFAULTS, "reset")
