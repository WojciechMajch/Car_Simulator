class_name JunkyardShopPanel
extends Control
## The junkyard counter: buy parts, sell inventory items (scrap included) and
## sell the player's car parked in the transaction zone.
##
## The panel never changes money, items or cars itself; every button calls a
## trade on the Junkyard and shows the result.

signal close_requested

const ICON_SIZE := Vector2(40, 40)
## The panel closes when the player is farther than this from where it opened.
const MAX_DISTANCE: float = 6.0

var inventory: PlayerInventory
var wallet: PlayerWallet
var junkyard: Junkyard
var trader: VehicleInteraction

var _balance_label: Label
var _title_label: Label
var _tagline_label: Label
var _status_label: Label
var _buy_list: VBoxContainer
var _sell_list: VBoxContainer
var _vehicle_box: VBoxContainer
var _opened_at: Vector3
var _refresh_time: float = 0.0
var _rebuild_queued: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.03, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.07, 0.96)
	style.border_color = Color("#737366")
	style.set_border_width_all(1)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override(&"panel", style)
	panel.custom_minimum_size = Vector2(980, 560)
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override(&"separation", 12)
	panel.add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	_title_label = _label("JUNKYARD", 22)
	header.add_child(_title_label)
	_tagline_label = _label("", 14, Color("#c5b99d"))
	header.add_child(_tagline_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_balance_label = _label("", 22)
	header.add_child(_balance_label)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	_buy_list = _column(columns, "BUY PARTS")
	_sell_list = _column(columns, "SELL ITEMS")
	_vehicle_box = _column(columns, "SELL YOUR CAR")

	var footer := HBoxContainer.new()
	root.add_child(footer)
	_status_label = _label("", 15)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status_label)
	footer.add_child(_label("E / Esc to close", 13, Color("#c5b99d")))
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close_requested.emit)
	footer.add_child(close_button)


func open(value: Junkyard, by: VehicleInteraction) -> void:
	junkyard = value
	trader = by
	_opened_at = _trader_position()
	_status_label.text = ""
	if not wallet.changed.is_connected(_on_changed):
		wallet.changed.connect(_on_changed)
		inventory.slots_changed.connect(_queue_rebuild)
	if not junkyard.display_changed.is_connected(_queue_rebuild):
		junkyard.display_changed.connect(_queue_rebuild)
	_rebuild()
	show()


func close() -> void:
	if wallet != null and wallet.changed.is_connected(_on_changed):
		wallet.changed.disconnect(_on_changed)
		inventory.slots_changed.disconnect(_queue_rebuild)
	if is_instance_valid(junkyard) and junkyard.display_changed.is_connected(_queue_rebuild):
		junkyard.display_changed.disconnect(_queue_rebuild)
	junkyard = null
	trader = null
	hide()


## False once the junkyard is gone or the player has walked away.
func is_usable() -> bool:
	return (
		is_instance_valid(junkyard) and is_instance_valid(trader)
		and _trader_position().distance_to(_opened_at) <= MAX_DISTANCE
	)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"quit_game"):
		get_viewport().set_input_as_handled()
		close_requested.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	# The car in the zone can change without a signal (it rolls in or out).
	_refresh_time -= delta
	if _refresh_time <= 0.0:
		_refresh_time = 0.5
		_rebuild_vehicle()


# --- Trades -----------------------------------------------------------------

func buy(item: ItemDefinition) -> String:
	return _report(junkyard.buy_item(wallet, inventory, item), "Bought %s" % item.item_name)


func sell(slot: int) -> String:
	var item: ItemDefinition = inventory.item_at(slot)
	var done: String = "Sold %s for %s" % [item.item_name, PlayerWallet.format(junkyard.item_sell_price(item))] if item != null else ""
	return _report(junkyard.sell_item(wallet, inventory, slot), done)


func sell_vehicle() -> String:
	var vehicle: Node3D = junkyard.sellable_vehicle_for(trader.get_peer_id())
	var price: int = junkyard.vehicle_sell_price(vehicle) if vehicle != null else 0
	return _report(junkyard.sell_vehicle(wallet, trader.get_peer_id(), vehicle),
		"Sold your car for %s" % PlayerWallet.format(price))


func _report(problem: String, success: String) -> String:
	_status_label.text = success if problem.is_empty() else problem
	_status_label.add_theme_color_override(&"font_color",
		Color("#b9d98c") if problem.is_empty() else Color("#e8836b"))
	_queue_rebuild()
	return problem


# --- Layout -------------------------------------------------------------------

func _on_changed(_balance: int) -> void:
	_queue_rebuild()


## Rebuilds after the current signal: a button must not be freed while it is
## still emitting `pressed`.
func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if not is_instance_valid(junkyard):
		return
	_balance_label.text = PlayerWallet.format(wallet.balance)
	_title_label.text = junkyard.display_name.to_upper()
	_tagline_label.text = ("   " + junkyard.pricing.tagline) if junkyard.pricing != null else ""
	_clear(_buy_list)
	for item: ItemDefinition in junkyard.catalog.items_for_sale:
		var cost: int = junkyard.item_buy_price(item)
		if item == null or cost <= 0:
			continue
		var button := _row(_buy_list, item, PlayerWallet.format(cost), "Buy")
		button.disabled = not wallet.can_afford(cost)
		button.pressed.connect(buy.bind(item))
	_clear(_sell_list)
	var any: bool = false
	for slot in inventory.slot_count:
		var item: ItemDefinition = inventory.item_at(slot)
		if item == null:
			continue
		any = true
		var pays: int = junkyard.item_sell_price(item)
		var price: String = PlayerWallet.format(pays) if pays > 0 else "not bought"
		var button := _row(_sell_list, item, price, "Sell")
		button.disabled = pays <= 0
		button.pressed.connect(sell.bind(slot))
	if not any:
		_sell_list.add_child(_label("Your inventory is empty.", 14, Color("#c5b99d")))
	_rebuild_vehicle()


func _rebuild_vehicle() -> void:
	if not is_instance_valid(junkyard) or not is_instance_valid(trader):
		return
	_clear(_vehicle_box)
	var vehicle: Node3D = junkyard.sellable_vehicle_for(trader.get_peer_id())
	if vehicle == null:
		_vehicle_box.add_child(_label(
			"Park a car you own inside the red lines beside the office, get out, and sell it here.",
			14, Color("#c5b99d"), true))
		_vehicle_box.add_child(_label(
			"Cars for sale stand in the bays between the white lines. Press F at one to buy it; it is handed over in the red zone.",
			14, Color("#c5b99d"), true))
		return
	_vehicle_box.add_child(_label(JunkyardPriceTag._vehicle_name(vehicle), 18))
	_vehicle_box.add_child(_label("Offer: %s" % PlayerWallet.format(junkyard.vehicle_sell_price(vehicle)), 16))
	var problem: String = junkyard.vehicle_sale_problem(trader.get_peer_id(), vehicle)
	if not problem.is_empty():
		_vehicle_box.add_child(_label(problem, 14, Color("#e8836b"), true))
	var button := Button.new()
	button.text = "Sell car"
	button.disabled = not problem.is_empty()
	button.pressed.connect(sell_vehicle)
	_vehicle_box.add_child(button)


func _column(parent: Control, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 8)
	parent.add_child(column)
	column.add_child(_label(title, 16, Color("#e0b17c")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 6)
	scroll.add_child(list)
	return list


func _row(list: VBoxContainer, item: ItemDefinition, price: String, action: String) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	list.add_child(row)
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var name_label := _label(item.item_name, 15)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(_label(price, 15, Color("#e6d9bb")))
	var button := Button.new()
	button.text = action
	button.custom_minimum_size = Vector2(64, 0)
	row.add_child(button)
	return button


func _label(text: String, font_size: int, color: Color = Color("#e1d7bc"), wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(260, 0)
	return label


func _clear(container: Container) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _trader_position() -> Vector3:
	if is_instance_valid(trader) and is_instance_valid(trader.player):
		return trader.player.global_position
	return Vector3.ZERO
