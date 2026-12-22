class_name MoneyHud
extends VBoxContainer
## The wallet balance in the top-right corner, shown on foot and while driving.
## A change floats below it for a moment ("+$245", "-$500").

var wallet: PlayerWallet:
	set(value):
		if wallet != null and wallet.changed.is_connected(_show):
			wallet.changed.disconnect(_show)
		wallet = value
		if wallet != null:
			wallet.changed.connect(_show)
			_balance = wallet.balance
			_show(wallet.balance)
## The balance as shown.
var text: String:
	get:
		return _amount.text

var _balance: int = 0
var _amount := UiKit.label("", &"PriceLabel")
var _change := UiKit.panel(&"ChipPanel")
var _change_label := UiKit.label("", &"PriceLabel")
var _fade: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 4)
	var chip := UiKit.panel(&"ChipPanel")
	chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	var line := UiKit.box(false, 8)
	line.add_child(UiKit.badge("$", &"warning"))
	line.add_child(_amount)
	chip.add_child(line)
	add_child(chip)
	_change.size_flags_horizontal = Control.SIZE_SHRINK_END
	_change.add_child(_change_label)
	_change.modulate.a = 0.0
	add_child(_change)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var margin: int = get_theme_constant(&"margin", &"UI")
	offset_left = -margin
	offset_right = -margin
	offset_top = margin
	offset_bottom = margin


func _show(balance: int) -> void:
	_amount.text = PlayerWallet.format(balance)
	var change: int = balance - _balance
	_balance = balance
	if change == 0 or not is_inside_tree():
		return
	_change_label.text = ("+" if change > 0 else "") + PlayerWallet.format(change)
	_change_label.add_theme_color_override(&"font_color",
		get_theme_color(&"good" if change > 0 else &"warning", &"UI"))
	if _fade != null:
		_fade.kill()
	_change.modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(_change, "modulate:a", 1.0, 0.12)
	_fade.tween_interval(1.3)
	_fade.tween_property(_change, "modulate:a", 0.0, 0.4)
