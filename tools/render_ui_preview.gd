extends SceneTree
## Renders the UI style mockup from resources/ui/game_theme.tres:
## docs/art/ui_preview.png (HUD above menus, 1920 x 1080 each) and
## docs/art/ui/phase0_<hud|menus>_<W>x<H>.png for every supported resolution.
## Only a picture of the target look: nothing here is wired to the game.
## Needs a display: godot --path . -s tools/render_ui_preview.gd

const OUT := "res://docs/art/ui_preview.png"
const OUT_DIR := "res://docs/art/ui/"
const BASE := Vector2i(1152, 648)
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const ICONS := "res://resources/items/icons/"

var _theme: Theme


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_theme = load("res://resources/ui/game_theme.tres") as Theme
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var sheet := Image.create(1920, 2160, false, Image.FORMAT_RGB8)
	for size: Vector2i in SIZES:
		for page: String in ["hud", "menus"]:
			var image: Image = await _render(_hud() if page == "hud" else _menus(), size)
			image.save_png(ProjectSettings.globalize_path("%sphase0_%s_%dx%d.png" % [OUT_DIR, page, size.x, size.y]))
			if size.x == 1920:
				sheet.blit_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i(0, 0 if page == "hud" else 1080))
	sheet.save_png(ProjectSettings.globalize_path(OUT))
	print("render_ui_preview: done")
	quit()


## Draws `page` like the game window would at `size` (stretch canvas_items).
func _render(page: Control, size: Vector2i) -> Image:
	var view := SubViewport.new()
	view.size = size
	view.size_2d_override = BASE
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(page)
	page.theme = _theme
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	view.queue_free()
	return image


# --- HUD -----------------------------------------------------------------------

func _hud() -> Control:
	var page := _page()
	# The crosshair dot, at its larger size over something interactive.
	var cross := _drawn(Vector2(24, 24), func(c: Control) -> void:
		c.draw_circle(Vector2(12, 12), 6, _ui("dark"), true, -1, true)
		c.draw_circle(Vector2(12, 12), 4, _ui("text"), true, -1, true))
	_pin(page, cross, Control.PRESET_CENTER)

	var prompts := _box(true, 6)
	prompts.add_child(_prompt("F", "Remove Radiator", 0.65, "68%"))
	prompts.add_child(_prompt("E", "Close hood"))
	_pin(page, prompts, Control.PRESET_CENTER)
	prompts.grow_vertical = Control.GROW_DIRECTION_END
	prompts.offset_top = 28
	prompts.offset_bottom = 28

	var money := _box(true, 4)
	var chip := _panel("ChipPanel")
	var line := _box(false, 8)
	line.add_child(_coin())
	line.add_child(_label("$1,240", "PriceLabel"))
	chip.add_child(line)
	money.add_child(chip)
	var change := _panel("ChipPanel")
	change.size_flags_horizontal = Control.SIZE_SHRINK_END
	var gain := _label("+$245", "PriceLabel")
	gain.add_theme_color_override(&"font_color", _ui("good"))
	change.add_child(gain)
	money.add_child(change)
	_pin(page, money, Control.PRESET_TOP_RIGHT, Vector2(-16, 16))

	var toasts := _box(true, 6)
	toasts.add_child(_toast("info", "i", "Engine picked up"))
	toasts.add_child(_toast("warning", "!", "Inventory full"))
	toasts.add_child(_toast("error", "×", "Not enough money"))
	_pin(page, toasts, Control.PRESET_CENTER_TOP, Vector2(0, 16))

	var hotbar := _box(false, 8)
	hotbar.add_child(_slot(1, "revolver"))
	hotbar.add_child(_slot(2, "radiator", 1, 0.68, "SlotSelectedPanel"))
	hotbar.add_child(_slot(3, "metal_scrap", 24))
	hotbar.add_child(_slot(4, "battery", 1, 0.08))
	hotbar.add_child(_slot(5))
	_pin(page, hotbar, Control.PRESET_CENTER_BOTTOM, Vector2(0, -16))
	return page


func _prompt(key: String, action: String, held: float = -1.0, detail: String = "") -> Control:
	var chip := _panel("ChipPanel")
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var line := _box(false, 10)
	chip.add_child(line)
	var cap := _keycap(key)
	if held >= 0.0:
		# Holding: a ring fills around the key.
		var ring := _drawn(Vector2(42, 42), func(c: Control) -> void:
			c.draw_arc(Vector2(21, 21), 18.5, 0, TAU, 48, Color(_ui("text"), 0.2), 4, true)
			c.draw_arc(Vector2(21, 21), 18.5, -PI / 2, -PI / 2 + TAU * held, 48, _ui("accent"), 4, true))
		var middle := CenterContainer.new()
		middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		middle.add_child(cap)
		ring.add_child(middle)
		line.add_child(ring)
	else:
		line.add_child(cap)
	line.add_child(_label(action))
	if not detail.is_empty():
		line.add_child(_label(detail, "HintLabel"))
	return chip


func _keycap(key: String) -> Control:
	var cap := _panel("KeycapPanel")
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_child(_label(key, "KeycapLabel"))
	return cap


func _toast(kind: String, sign: String, message: String) -> Control:
	var toast := _panel("Toast%sPanel" % kind.capitalize())
	toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var line := _box(false, 10)
	line.add_child(_badge(sign, _ui(kind)))
	line.add_child(_label(message))
	toast.add_child(line)
	return toast


# --- Menus -----------------------------------------------------------------------

func _menus() -> Control:
	var page := _page()
	var shade := ColorRect.new()
	shade.color = Color(_ui("dark"), 0.45)
	page.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shop := PanelContainer.new()
	shop.custom_minimum_size = Vector2(690, 530)
	var column := _box(true, 10)
	shop.add_child(column)
	column.add_child(_header("Dusty Mile Junkyard", "$1,240"))
	var tabs := TabBar.new()
	tabs.add_tab("Buy")
	tabs.add_tab("Sell")
	tabs.current_tab = 1
	column.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	scroll.add_child(grid)
	for card: Array in [["Metal Scrap ×24", "metal_scrap", "$8 each", 1.0, false], ["Battery", "battery", "$12", 0.08, false],
			["Radiator", "radiator", "$84", 0.68, false], ["Inline 4 Engine", "engine_i4", "$398", 0.52, false],
			["V6 Diesel Engine", "engine_v6", "$682", 0.24, false], ["Revolver", "revolver", "not bought here", 1.0, true],
			["Oil Filter", "oil_filter", "$14", 0.95, false], ["Spark Plug ×4", "spark_plug", "$9 each", 1.0, false],
			["Air Filter", "air_filter", "$11", 0.71, false], ["Piston", "piston", "$70", 0.88, false]]:
		grid.add_child(_card(card[0], card[1], card[2], card[3], card[4]))
	column.add_child(_footer("Close"))
	_pin(page, shop, Control.PRESET_CENTER_LEFT, Vector2(24, 0))

	var side := _box(true, 12)
	side.add_child(_parts_panel())
	side.add_child(_trunk_panel())
	_pin(page, side, Control.PRESET_CENTER_RIGHT, Vector2(-24, 0))

	var dim := ColorRect.new()
	dim.color = Color(_ui("dark"), 0.3)
	shop.add_child(dim)
	_pin(page, _dialog(), Control.PRESET_CENTER_LEFT, Vector2(194, 20))
	return page


func _header(title: String, value: String) -> Control:
	var column := _box(true, 8)
	var line := _box(false, 8)
	var name := _label(title, "TitleLabel")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name)
	if not value.is_empty():
		line.add_child(_coin())
		line.add_child(_label(value, "PriceLabel"))
	column.add_child(line)
	column.add_child(HSeparator.new())
	return column


func _footer(action: String) -> Control:
	var line := _box(false, 8)
	line.alignment = BoxContainer.ALIGNMENT_END
	line.add_child(_keycap("Esc"))
	line.add_child(_label(action, "HintLabel"))
	return line


func _card(title: String, icon: String, price: String, condition: float, disabled: bool) -> Control:
	var card := _panel("CardPanel")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := _box(false, 10)
	card.add_child(line)
	line.add_child(_icon(icon, 40))
	var text := _box(true, 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(_label(title))
	var values := _box(false, 8)
	values.add_child(_label(price, "PriceLabel"))
	if condition < 1.0:
		var bar := _condition(condition)
		bar.custom_minimum_size = Vector2(56, 6)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		values.add_child(bar)
		values.add_child(_label("%d%%" % roundi(condition * 100), "HintLabel"))
	text.add_child(values)
	line.add_child(text)
	var buy := Button.new()
	buy.text = "Sell"
	buy.disabled = disabled
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(buy)
	return card


func _dialog() -> Control:
	var dialog := _panel("DialogPanel")
	dialog.custom_minimum_size.x = 350
	var column := _box(true, 12)
	dialog.add_child(column)
	column.add_child(_label("Sell 12 × Metal Scrap?", "HeaderLabel"))
	var amount := HSlider.new()
	amount.max_value = 24
	amount.value = 12
	column.add_child(amount)
	var total := _box(false, 8)
	var each := _label("$8 each", "HintLabel")
	each.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total.add_child(each)
	total.add_child(_coin())
	total.add_child(_label("$96", "PriceLabel"))
	column.add_child(total)
	var actions := _box(false, 8)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var cancel := Button.new()
	cancel.text = "Cancel"
	actions.add_child(cancel)
	var confirm := Button.new()
	confirm.text = "Confirm sale"
	confirm.theme_type_variation = &"AccentButton"
	actions.add_child(confirm)
	column.add_child(actions)
	return dialog


func _parts_panel() -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = 380
	var column := _box(true, 6)
	frame.add_child(column)
	column.add_child(_header("Engine parts", ""))
	for part: Array in [["Battery", "battery", 0.08], ["Radiator", "radiator", 0.68], ["Oil filter", "oil_filter", -1.0],
			["Spark plug 1", "spark_plug", 0.91]]:
		var line := _box(false, 10)
		line.add_child(_icon(part[1], 26))
		var name := _label(part[0])
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name)
		var condition: float = part[2]
		if condition < 0.0:
			line.add_child(_badge("!", _ui("error")))
			line.add_child(_label("Missing"))
		else:
			var bar := _condition(condition)
			bar.custom_minimum_size = Vector2(110, 8)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(bar)
			var percent := _label("%d%%" % roundi(condition * 100))
			percent.custom_minimum_size.x = 38
			percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(percent)
		column.add_child(line)
	return frame


func _trunk_panel() -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = 380
	var column := _box(true, 10)
	frame.add_child(column)
	column.add_child(_header("Trunk", ""))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	column.add_child(grid)
	grid.add_child(_slot(0, "jerry_can"))
	grid.add_child(_slot(0, "metal_scrap", 24))
	grid.add_child(_slot(0, "engine_v6", 1, 0.24))
	grid.add_child(_slot(0, "", 1, -1.0, "SlotTargetPanel"))
	for i in 6:
		grid.add_child(_slot(0))
	# Dragging: the item follows the cursor, the slot under it lights up.
	var drag := _icon("piston", 48)
	drag.modulate.a = 0.85
	var tip := _panel("DialogPanel")
	tip.add_theme_stylebox_override(&"panel", _theme.get_stylebox("panel", "TooltipPanel"))
	var lines := _box(true, 0)
	lines.add_child(_label("V6 Diesel Engine", "HeaderLabel"))
	lines.add_child(_label("Condition 24%  ·  sells for $682", "HintLabel"))
	tip.add_child(lines)
	var place := func() -> void:
		var origin: Vector2 = grid.get_global_rect().position
		drag.global_position = origin + Vector2(3 * 70 + 18, 22)
		tip.global_position = origin + Vector2(20, 84)
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(layer)
	drag.top_level = true
	tip.top_level = true
	layer.add_child(tip)
	layer.add_child(drag)
	grid.sort_children.connect(func() -> void: place.call_deferred())
	return frame


# --- Building blocks --------------------------------------------------------------

func _page() -> Control:
	var page := Control.new()
	var back := TextureRect.new()
	back.texture = ImageTexture.create_from_image(Image.load_from_file(
		ProjectSettings.globalize_path("res://docs/art/style_preview.png")))
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	page.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return page


func _slot(number: int, icon: String = "", count: int = 1, condition: float = -1.0, type: String = "SlotPanel") -> Control:
	var slot := _panel(type)
	var side: int = _theme.get_constant("slot", "UI")
	slot.custom_minimum_size = Vector2(side, side)
	var inside := Control.new()
	slot.add_child(inside)
	if not icon.is_empty():
		var picture := _icon(icon, 48)
		inside.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	if number > 0:
		var label := _label(str(number), "HintLabel")
		label.position = Vector2(7, 3)
		inside.add_child(label)
	if count > 1:
		var label := _label(str(count), "HudLabel")
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		inside.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		label.position -= Vector2(6, 2)
	if condition >= 0.0:
		var bar := _condition(condition)
		inside.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bar.offset_left = 7
		bar.offset_right = -7
		bar.offset_top = -11
		bar.offset_bottom = -6
	return slot


func _condition(value: float) -> Control:
	var color: Color = _ui("good") if value >= 0.3 else (_ui("warning") if value >= 0.1 else _ui("error"))
	return _drawn(Vector2(20, 5), func(c: Control) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(_ui("dark"), 0.95))
		c.draw_rect(Rect2(Vector2.ONE, Vector2((c.size.x - 2) * value, c.size.y - 2)), color))


func _coin() -> Control:
	return _badge("$", _ui("warning"))


func _badge(sign: String, color: Color) -> Control:
	return _drawn(Vector2(20, 20), func(c: Control) -> void:
		c.draw_circle(Vector2(10, 10), 10, color, true, -1, true)
		var font: Font = _theme.get_font("font", "TitleLabel")
		var width: float = font.get_string_size(sign, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		c.draw_string(font, Vector2(10 - width / 2, 15), sign, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, _ui("dark")))


func _drawn(size: Vector2, painter: Callable) -> Control:
	var control := Control.new()
	control.custom_minimum_size = size
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.draw.connect(painter.bind(control))
	return control


func _icon(file: String, side: int) -> Control:
	var icon := TextureRect.new()
	icon.texture = load(ICONS + file + ".png") as Texture2D
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon


func _label(text: String, type: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = type
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _panel(type: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = type
	return panel


func _box(vertical: bool, gap: int) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override(&"separation", gap)
	return box


func _pin(page: Control, control: Control, preset: Control.LayoutPreset, offset: Vector2 = Vector2.ZERO) -> void:
	page.add_child(control)
	control.set_anchors_and_offsets_preset(preset)
	var left: bool = preset in [Control.PRESET_CENTER_LEFT]
	var right: bool = preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_CENTER_RIGHT]
	control.grow_horizontal = (Control.GROW_DIRECTION_END if left else
		Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_BOTH)
	control.grow_vertical = (Control.GROW_DIRECTION_END if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_CENTER_TOP] else
		Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_BOTH)
	control.offset_left += offset.x
	control.offset_right += offset.x
	control.offset_top += offset.y
	control.offset_bottom += offset.y


func _ui(key: String) -> Color:
	return _theme.get_color(key, "UI")
