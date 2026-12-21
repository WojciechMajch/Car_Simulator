class_name JunkyardShopPanel
extends Control
## The junkyard counter: buy parts, sell inventory items (any amount of a
## stack, or all scrap at once, always after a confirmation showing the price
## per item and the total) and sell the player's car parked in the
## transaction zone.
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
var _confirm_box: HBoxContainer
var _confirm_label: Label
## The sale waiting for confirmation: {"item", "amount"} or {"scrap": true}.
var _pending: Dictionary = {}
## Chosen amount per item, kept while the panel is rebuilt.
var _amounts: Dictionary = {}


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
	panel.custom_minimum_size = Vector2(1060, 580)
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

	_confirm_box = HBoxContainer.new()
	_confirm_box.add_theme_constant_override(&"separation", 10)
	root.add_child(_confirm_box)
	_confirm_label = _label("", 16, Color("#f0d9a8"))
	_confirm_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_box.add_child(_confirm_label)
	var confirm_button := Button.new()
	confirm_button.name = "Confirm"
	confirm_button.text = "Confirm sale"
	confirm_button.pressed.connect(confirm)
	_confirm_box.add_child(confirm_button)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(cancel)
	_confirm_box.add_child(cancel_button)
	_confirm_box.hide()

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
	_amounts.clear()
	cancel()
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
	cancel()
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
	var done: String = "Sold %s for %s" % [item.item_name, PlayerWallet.format(junkyard.slot_sell_price(inventory, slot))] if item != null else ""
	return _report(junkyard.sell_item(wallet, inventory, slot), done)


## Buys the used engine at `index` of the yard's engine stock.
func buy_engine(index: int) -> String:
	var item: ItemDefinition = junkyard.engine_stock[index]["item"]
	var fits: bool = inventory.space_for(item) > 0
	return _report(junkyard.buy_engine(wallet, inventory, index),
		"Bought %s" % item.item_name if fits else "Bought %s · it waits in the red zone" % item.item_name)


## Asks to sell the one item in `slot` (engines: each priced by its parts).
func request_sell_slot(slot: int) -> String:
	var item: ItemDefinition = inventory.item_at(slot)
	var price: int = junkyard.slot_sell_price(inventory, slot)
	if item == null or price <= 0:
		return _report("Nothing to sell", "")
	_pending = {"slot": slot, "item": item}
	return _ask("Sell %s for %s?" % [item.item_name, PlayerWallet.format(price)])


## Asks to sell `amount` of `item` (clamped to what the player holds). Nothing
## changes until `confirm`. Returns the question, or the problem.
func request_sell(item: ItemDefinition, amount: int) -> String:
	var held: int = inventory.count_of(item) if item != null else 0
	if held == 0:
		return _report("Nothing to sell", "")
	var price: int = junkyard.item_sell_price(item)
	if price <= 0:
		return _report("The junkyard does not buy %s" % item.item_name, "")
	amount = clampi(amount, 1, held)
	_pending = {"item": item, "amount": amount}
	return _ask("Sell %d × %s at %s each = %s?" % [amount, item.item_name, PlayerWallet.format(price),
		PlayerWallet.format(price * amount)])


## Asks to sell all scrap; nothing changes until `confirm`.
func request_sell_all_scrap() -> String:
	var found: Dictionary = junkyard.scrap_in(inventory)
	if found.is_empty():
		return _report("You have no scrap", "")
	var parts: PackedStringArray = []
	for item: ItemDefinition in found:
		parts.append("%d × %s at %s" % [int(found[item]), item.item_name, PlayerWallet.format(junkyard.item_sell_price(item))])
	_pending = {"scrap": true}
	return _ask("Sell all scrap: %s = %s?" % [", ".join(parts), PlayerWallet.format(junkyard.scrap_quote(inventory))])


## What the waiting sale pays; 0 when nothing waits.
func pending_total() -> int:
	if _pending.has("scrap"):
		return junkyard.scrap_quote(inventory)
	if _pending.has("slot"):
		return junkyard.slot_sell_price(inventory, int(_pending["slot"]))
	if _pending.has("item"):
		return junkyard.sell_quote(_pending["item"], int(_pending["amount"]))
	return 0


func has_pending() -> bool:
	return not _pending.is_empty()


## Carries out the waiting sale.
func confirm() -> String:
	if _pending.is_empty():
		return "Nothing to confirm"
	var pays: int = pending_total()
	var sale: Dictionary = _pending
	cancel()
	if sale.has("scrap"):
		return _report(junkyard.sell_all_scrap(wallet, inventory), "Sold all scrap for %s" % PlayerWallet.format(pays))
	if sale.has("slot"):
		if inventory.item_at(int(sale["slot"])) != sale["item"]:
			return _report("Nothing to sell", "")
		return _report(junkyard.sell_item(wallet, inventory, int(sale["slot"])),
			"Sold %s for %s" % [(sale["item"] as ItemDefinition).item_name, PlayerWallet.format(pays)])
	var item: ItemDefinition = sale["item"]
	var amount: int = int(sale["amount"])
	_amounts.erase(item)
	return _report(junkyard.sell_items(wallet, inventory, item, amount),
		"Sold %d × %s for %s" % [amount, item.item_name, PlayerWallet.format(pays)])


func cancel() -> void:
	_pending = {}
	if _confirm_box != null:
		_confirm_box.hide()


func _ask(question: String) -> String:
	_confirm_label.text = question
	_confirm_box.show()
	_status_label.text = ""
	return question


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
	if not junkyard.engine_stock.is_empty():
		_buy_list.add_child(_label("USED ENGINES", 15, Color("#d9a95b")))
	for index in junkyard.engine_stock.size():
		var engine: EngineDefinition = junkyard.engine_stock[index]["item"]
		var cost: int = junkyard.engine_price(index)
		var condition: int = roundi(engine.condition(junkyard.engine_stock[index]["state"]) * 100.0)
		var button := _row(_buy_list, engine, PlayerWallet.format(cost), "Buy")
		(button.get_parent().get_child(1) as Label).text = "%s (%d%%)" % [engine.item_name, condition]
		button.disabled = not wallet.can_afford(cost)
		button.pressed.connect(buy_engine.bind(index))
	_rebuild_sell_list()
	_rebuild_vehicle()


## One row per kind of item (stacks over all slots added up), each with an
## amount to sell and the price per item and in total; "Sell all scrap" on top.
func _rebuild_sell_list() -> void:
	_clear(_sell_list)
	var scrap_total: int = junkyard.scrap_quote(inventory)
	var scrap_count: int = 0
	for amount: int in junkyard.scrap_in(inventory).values():
		scrap_count += amount
	var all_scrap := Button.new()
	all_scrap.name = "SellAllScrap"
	all_scrap.text = ("Sell all scrap (%d for %s)" % [scrap_count, PlayerWallet.format(scrap_total)]
		if scrap_count > 0 else "Sell all scrap")
	all_scrap.disabled = scrap_count == 0
	all_scrap.pressed.connect(request_sell_all_scrap)
	_sell_list.add_child(all_scrap)
	var kinds: Array[ItemDefinition] = []
	for slot in inventory.slot_count:
		var item: ItemDefinition = inventory.item_at(slot)
		if item is EngineDefinition:
			_engine_sell_row(slot)
		elif item != null and not kinds.has(item):
			kinds.append(item)
	for item: ItemDefinition in kinds:
		_sell_row(item, inventory.count_of(item))
	if _sell_list.get_child_count() == 1:
		_sell_list.add_child(_label("Your inventory is empty.", 14, Color("#c5b99d")))
	# Drop a waiting sale the inventory no longer covers.
	if _pending.has("slot"):
		if inventory.item_at(int(_pending["slot"])) != _pending["item"]:
			cancel()
	elif _pending.has("item") and inventory.count_of(_pending["item"]) < int(_pending["amount"]):
		cancel()
	elif _pending.has("scrap") and scrap_count == 0:
		cancel()


## One row per engine: each is priced by the condition of its parts.
func _engine_sell_row(slot: int) -> void:
	var engine := inventory.item_at(slot) as EngineDefinition
	var condition: int = roundi(engine.condition(inventory.state_at(slot)) * 100.0)
	var button := _row(_sell_list, engine, PlayerWallet.format(junkyard.slot_sell_price(inventory, slot)), "Sell")
	(button.get_parent().get_child(1) as Label).text = "%s (%d%%)" % [engine.item_name, condition]
	button.pressed.connect(request_sell_slot.bind(slot))


func _sell_row(item: ItemDefinition, held: int) -> void:
	var unit: int = junkyard.item_sell_price(item)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	_sell_list.add_child(row)
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override(&"separation", 0)
	row.add_child(text)
	text.add_child(_label("%s ×%d" % [item.item_name, held] if held > 1 else item.item_name, 15))
	var amount: int = clampi(int(_amounts.get(item, 1)), 1, held)
	var price := _label("", 13, Color("#e6d9bb"))
	text.add_child(price)
	var show_price := func(count: int) -> void:
		price.text = ("%s each · %s" % [PlayerWallet.format(unit), PlayerWallet.format(unit * count)]
			if unit > 0 else "not bought here")
	show_price.call(amount)
	if held > 1:
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = held
		spin.value = amount
		spin.custom_minimum_size = Vector2(72, 0)
		spin.value_changed.connect(func(value: float) -> void:
			_amounts[item] = int(value)
			show_price.call(int(value)))
		row.add_child(spin)
	var button := Button.new()
	button.text = "Sell"
	button.custom_minimum_size = Vector2(56, 0)
	button.disabled = unit <= 0
	button.pressed.connect(func() -> void: request_sell(item, int(_amounts.get(item, 1))))
	row.add_child(button)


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
