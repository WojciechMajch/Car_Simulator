extends SceneTree
## Writes resources/art/palette.png from ArtPalette.COLORS.
## Run with godot --headless --path . -s tools/build_palette.gd

func _initialize() -> void:
	var error := ArtPalette.build_image().save_png(ProjectSettings.globalize_path(ArtPalette.PNG_PATH))
	print("[palette] %s %s" % [ArtPalette.PNG_PATH, "ok" if error == OK else error_string(error)])
	quit()
