extends SceneTree
## Photographs the real main menu for every supported resolution:
## docs/art/ui/phase3_<main_menu|settings>_<W>x<H>.png. Needs a display:
## godot --path . --quit-after 600 -s tools/render_main_menu.gd

const OUT := "res://docs/art/ui/phase3_%s_%dx%d.png"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# Pictures of the defaults, without touching the player's own settings.
	GameSettings.save_path = ""
	var view := SubViewport.new()
	view.size_2d_override = Vector2i(1152, 648)
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var menu := (load("res://main_menu.tscn") as PackedScene).instantiate() as MainMenu
	view.add_child(menu)
	for page: String in ["main_menu", "settings"]:
		if page == "settings":
			menu.settings_button.pressed.emit()
		for size: Vector2i in SIZES:
			view.size = size
			await create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			var image: Image = view.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			image.save_png(ProjectSettings.globalize_path(OUT % [page, size.x, size.y]))
	print("render_main_menu: done")
	quit()
