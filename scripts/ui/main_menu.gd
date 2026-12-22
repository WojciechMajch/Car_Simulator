class_name MainMenu
extends Control
## Start screen of the game. The background is a photo of the island
## (tools/render_menu_background.gd), so the menu is there at once and the map
## only loads when the player starts.

const GAME: String = "res://island.tscn"
const BACKGROUND: Texture2D = preload("res://resources/ui/main_menu_background.png")
const MARGIN := Vector2(64, 72)
const SETTINGS_LEFT: float = 504.0
const BUTTON_SIZE := Vector2(250, 48)
const BUTTON_FONT_SIZE: int = 20

var play_button: Button
var settings_button: Button
var quit_button: Button
var settings: SettingsPanel

var _dim: ColorRect


func _ready() -> void:
	GameSettings.load_saved()
	GameSettings.apply(get_window())
	get_window().title = GameSettings.TITLE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The logo is made of polygons; the game itself needs no 2D antialiasing.
	get_viewport().msaa_2d = Viewport.MSAA_4X
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := _picture(BACKGROUND)
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(background)
	add_child(_side_shade())
	_dim = UiKit.shade()
	_dim.hide()
	add_child(_dim)

	var logo := GameLogo.new()
	logo.position = MARGIN
	add_child(logo)

	var list := UiKit.box(true, 10)
	play_button = _button(list, "Play", _play)
	settings_button = _button(list, "Settings", _toggle_settings)
	quit_button = _button(list, "Quit", func() -> void: get_tree().quit())
	add_child(list)
	list.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	list.position += Vector2(MARGIN.x, -92.0)

	settings = SettingsPanel.new()
	settings.position = Vector2(SETTINGS_LEFT, MARGIN.y)
	settings.closed.connect(_on_settings_closed)
	add_child(settings)
	_mark(play_button)
	play_button.grab_focus()


func _exit_tree() -> void:
	get_viewport().msaa_2d = Viewport.MSAA_DISABLED


func _unhandled_input(event: InputEvent) -> void:
	if settings.is_open and event.is_action_pressed(&"quit_game"):
		get_viewport().set_input_as_handled()
		settings.close()


func create_game() -> Node:
	var game: Node = (load(GAME) as PackedScene).instantiate()
	GameSettings.apply_to_cameras(game)
	return game


func _play() -> void:
	play_button.text = "Loading …"
	for button: Button in [play_button, settings_button, quit_button]:
		button.disabled = true
	if settings.is_open:
		settings.close()
	# Loading blocks the game, so the text has to be on screen first.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_node(create_game())


func _toggle_settings() -> void:
	if settings.is_open:
		settings.close()
		return
	_dim.show()
	_mark(settings_button)
	settings.open()


func _on_settings_closed() -> void:
	_dim.hide()
	_mark(play_button)
	settings_button.grab_focus()


## The accent shows the main action, or the page that is open.
func _mark(marked: Button) -> void:
	for button: Button in [play_button, settings_button, quit_button]:
		button.theme_type_variation = &"AccentButton" if button == marked else &""


func _button(list: BoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override(&"font_size", BUTTON_FONT_SIZE)
	button.pressed.connect(action)
	list.add_child(button)
	return button


## Darkens the left side behind the logo and the buttons.
func _side_shade() -> TextureRect:
	var rust: Color = ArtPalette.color(ArtPalette.RUST_DARK)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(rust.lerp(ArtPalette.color(ArtPalette.TIRE), 0.5), 0.8), Color(rust, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	var shade := _picture(texture)
	shade.anchor_right = 0.62
	return shade


func _picture(texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return picture
