extends SceneTree
## Builds resources/ui/game_theme.tres, the project-wide UI theme, from
## ArtPalette. Change values here, not in the .tres. Sizes are in UI units
## (the 1152 x 648 base canvas); see "UI" in docs/ART_STYLE.md.
## Run: godot --headless --path . -s tools/build_ui_theme.gd

const OUT := "res://resources/ui/game_theme.tres"
const P := preload("res://scripts/art/art_palette.gd")

const RADIUS_PANEL := 10
const RADIUS_CONTROL := 6
const RADIUS_SMALL := 4

var theme := Theme.new()
var dark: Color = P.color(P.TIRE)
var text: Color = P.color(P.PAINT_CREAM)
var muted: Color = P.color(P.BEACH_WET)
var accent: Color = P.color(P.MESA_LIGHT)
var panel: Color = Color(dark, 0.9)
var raised: Color = Color(dark.lerp(P.color(P.RUST_DARK), 0.4), 0.95)
var rim: Color = Color(P.color(P.SAND_LIGHT), 0.45)


func _initialize() -> void:
	_colors()
	_labels()
	_panels()
	_buttons()
	_fields()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var error: Error = ResourceSaver.save(theme, OUT)
	print("build_ui_theme: ", error_string(error))
	quit(0 if error == OK else 1)


## Named colours and sizes for controls that draw themselves:
## get_theme_color(&"accent", &"UI").
func _colors() -> void:
	var named := {
		"text": text, "muted": muted, "accent": accent, "panel": panel, "raised": raised, "rim": rim, "dark": dark,
		"info": P.color(P.SKY), "warning": P.color(P.PAINT_YELLOW), "error": P.color(P.PAINT_RED),
		"good": P.color(P.WATER),
	}
	for key: String in named:
		theme.set_color(key, "UI", named[key])
	var sizes := {"slot": 64, "slot_icon": 48, "row_icon": 40, "hud_icon": 20, "gap": 8, "margin": 16}
	for key: String in sizes:
		theme.set_constant(key, "UI", sizes[key])


func _labels() -> void:
	theme.default_font_size = 15
	var bold := FontVariation.new()
	bold.variation_embolden = 0.6
	theme.set_color("font_color", "Label", text)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)
	theme.set_constant("shadow_outline_size", "Label", 2)
	_label("TitleLabel", 24, text, bold)
	_label("HeaderLabel", 17, accent, bold)
	_label("PriceLabel", 16, P.color(P.SAND_LIGHT), bold)
	_label("HintLabel", 13, muted)
	_label("KeycapLabel", 15, dark, bold)
	theme.set_color("font_shadow_color", "KeycapLabel", Color.TRANSPARENT)
	# Straight on the world, without a panel behind it: a dark outline carries it.
	_label("HudLabel", 17, text, bold)
	theme.set_color("font_outline_color", "HudLabel", Color(dark, 0.9))
	theme.set_constant("outline_size", "HudLabel", 6)


func _label(type: String, size: int, color: Color, font: Font = null) -> void:
	theme.set_type_variation(type, "Label")
	theme.set_font_size("font_size", type, size)
	theme.set_color("font_color", type, color)
	if font != null:
		theme.set_font("font", type, font)


func _panels() -> void:
	var base := _box(panel, rim, RADIUS_PANEL, 16, 14)
	base.shadow_color = Color(0, 0, 0, 0.3)
	base.shadow_size = 6
	theme.set_stylebox("panel", "PanelContainer", base)
	theme.set_stylebox("panel", "Panel", base)
	_panel("ChipPanel", _box(panel, rim, RADIUS_CONTROL, 12, 6))
	_panel("CardPanel", _box(raised, Color(rim, 0.18), RADIUS_CONTROL, 10, 8))
	_panel("DialogPanel", _box(Color(dark, 1.0), accent, RADIUS_PANEL, 20, 16))
	_panel("SlotPanel", _box(Color(dark, 0.8), rim, RADIUS_CONTROL, 0, 0))
	_panel("SlotSelectedPanel", _box(raised, accent, RADIUS_CONTROL, 0, 0, 3))
	_panel("SlotTargetPanel", _box(Color(accent, 0.35), P.color(P.SAND_LIGHT), RADIUS_CONTROL, 0, 0, 2))
	var key := _box(text, P.color(P.SAND_SHADOW), RADIUS_CONTROL, 9, 3, 1)
	key.border_width_bottom = 3
	_panel("KeycapPanel", key)
	for kind: String in ["info", "warning", "error"]:
		var toast := _box(panel, theme.get_color(kind, "UI"), RADIUS_CONTROL, 14, 8, 0)
		toast.border_width_left = 5
		toast.corner_radius_top_left = 0
		toast.corner_radius_bottom_left = 0
		_panel("Toast%sPanel" % kind.capitalize(), toast)
	theme.set_stylebox("panel", "TooltipPanel", _box(Color(dark, 0.98), rim, RADIUS_CONTROL, 10, 6))
	theme.set_color("font_color", "TooltipLabel", text)
	theme.set_font_size("font_size", "TooltipLabel", 13)
	var line := StyleBoxLine.new()
	line.color = rim
	theme.set_stylebox("separator", "HSeparator", line)


func _panel(type: String, style: StyleBox) -> void:
	theme.set_type_variation(type, "PanelContainer")
	theme.set_stylebox("panel", type, style)


func _buttons() -> void:
	_button("Button", raised, rim, text)
	theme.set_type_variation("AccentButton", "Button")
	_button("AccentButton", accent, Color(P.color(P.SAND_LIGHT), 0.8), dark)
	# On/off switch: only the pill, no button box behind it.
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	theme.set_icon("checked", "CheckButton", _pill(accent, 32))
	theme.set_icon("unchecked", "CheckButton", _pill(P.color(P.ASPHALT), 12))
	# Tabs: the open one carries the accent.
	for type: String in ["TabBar", "TabContainer"]:
		theme.set_stylebox("tab_selected", type, _tab(raised, accent))
		theme.set_stylebox("tab_unselected", type, _tab(Color(dark, 0.6), Color.TRANSPARENT))
		theme.set_stylebox("tab_hovered", type, _tab(raised, rim))
		theme.set_stylebox("tab_focus", type, StyleBoxEmpty.new())
		theme.set_color("font_selected_color", type, accent)
		theme.set_color("font_unselected_color", type, muted)
		theme.set_color("font_hovered_color", type, text)
		theme.set_font_size("font_size", type, 16)
	theme.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	theme.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())


func _button(type: String, fill: Color, border: Color, font_color: Color) -> void:
	theme.set_stylebox("normal", type, _box(fill, border, RADIUS_CONTROL, 14, 6))
	theme.set_stylebox("hover", type, _box(fill.lightened(0.14), P.color(P.SAND_LIGHT), RADIUS_CONTROL, 14, 6))
	theme.set_stylebox("pressed", type, _box(fill.darkened(0.2), P.color(P.SAND_LIGHT), RADIUS_CONTROL, 14, 6))
	theme.set_stylebox("disabled", type, _box(Color(fill, 0.3), Color(border, 0.15), RADIUS_CONTROL, 14, 6))
	var focus := _box(Color.TRANSPARENT, accent if type == "Button" else text, RADIUS_CONTROL, 14, 6, 2)
	focus.draw_center = false
	theme.set_stylebox("focus", type, focus)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, type, font_color)
	theme.set_color("font_disabled_color", type, Color(muted, 0.5))
	theme.set_font_size("font_size", type, 15)


func _pill(fill: Color, knob: int) -> DPITexture:
	return DPITexture.create_from_string(
		('<svg xmlns="http://www.w3.org/2000/svg" width="44" height="24"><rect width="44" height="24" rx="12" fill="#%s"/>'
		+ '<circle cx="%d" cy="12" r="9" fill="#%s"/></svg>') % [fill.to_html(false), knob, text.to_html(false)])


func _tab(fill: Color, underline: Color) -> StyleBoxFlat:
	var style := _box(fill, underline, RADIUS_CONTROL, 22, 7, 0)
	style.corner_radius_bottom_left = 0
	style.corner_radius_bottom_right = 0
	style.border_width_bottom = 3
	return style


func _fields() -> void:
	var track := Color(P.color(P.ASPHALT), 0.75)
	theme.set_stylebox("background", "ProgressBar", _box(track, rim, RADIUS_SMALL, 0, 0, 0))
	theme.set_stylebox("fill", "ProgressBar", _box(accent, rim, RADIUS_SMALL, 0, 0, 0))
	theme.set_color("font_color", "ProgressBar", text)
	theme.set_font_size("font_size", "ProgressBar", 12)
	theme.set_stylebox("normal", "LineEdit", _box(Color(dark, 0.9), rim, RADIUS_CONTROL, 8, 5))
	theme.set_stylebox("focus", "LineEdit", _box(Color.TRANSPARENT, accent, RADIUS_CONTROL, 8, 5))
	theme.set_color("font_color", "LineEdit", text)
	theme.set_color("caret_color", "LineEdit", accent)
	for type: String in ["HSlider", "VSlider"]:
		var margin := 3.0
		theme.set_stylebox("slider", type, _box(track, rim, RADIUS_SMALL, margin, margin, 0))
		theme.set_stylebox("grabber_area", type, _box(accent, rim, RADIUS_SMALL, margin, margin, 0))
		theme.set_stylebox("grabber_area_highlight", type, _box(accent.lightened(0.2), rim, RADIUS_SMALL, margin, margin, 0))
	for type: String in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", type, _box(Color(track, 0.4), rim, RADIUS_SMALL, 4, 4, 0))
		theme.set_stylebox("grabber", type, _box(Color(muted, 0.55), rim, RADIUS_SMALL, 4, 4, 0))
		theme.set_stylebox("grabber_highlight", type, _box(accent, rim, RADIUS_SMALL, 4, 4, 0))
		theme.set_stylebox("grabber_pressed", type, _box(accent, rim, RADIUS_SMALL, 4, 4, 0))


func _box(fill: Color, border: Color, radius: int, margin_x: float, margin_y: float, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style
