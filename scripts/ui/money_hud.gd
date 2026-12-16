class_name MoneyHud
extends Label
## The wallet balance in the top-right corner, shown on foot and while driving.

var wallet: PlayerWallet:
	set(value):
		if wallet != null and wallet.changed.is_connected(_show):
			wallet.changed.disconnect(_show)
		wallet = value
		if wallet != null:
			wallet.changed.connect(_show)
			_show(wallet.balance)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_theme_font_size_override(&"font_size", 24)
	add_theme_color_override(&"font_color", Color("#e6d9bb"))
	add_theme_color_override(&"font_outline_color", Color(0.06, 0.05, 0.04, 0.9))
	add_theme_constant_override(&"outline_size", 6)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -260.0
	offset_right = -24.0
	offset_top = 18.0
	offset_bottom = 50.0


func _show(balance: int) -> void:
	text = PlayerWallet.format(balance)
