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

## The panel closes when the player is farther than this from where it opened.
const MAX_DISTANCE: float = 6.0

var inventory: PlayerInventory
var wallet: PlayerWallet
var junkyard: Junkyard
var trader: VehicleInteraction
var is_open: bool = false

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
var _tabs: TabContainer
var _confirm_box: Control
var _confirm_label: Label
var _confirm_total: Label
## How many to sell, in the dialog.
var _amount: HSlider
## The sale waiting for confirmation: {"item", "amount"} or {"scrap": true}.
var _pending: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UiKit.shade())
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 560)
	center.add_child(panel)

	var root := UiKit.box(true, 10)
	panel.add_child(root)
	var header := UiKit.box(false, 10)
	root.add_child(header)
	_title_label = UiKit.label("", &"TitleLabel")
	header.add_child(_title_label)
	_tagline_label = UiKit.label("", &"HintLabel")
	_tagline_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_tagline_label)
	header.add_child(UiKit.badge("$", &"warning"))
	_balance_label = UiKit.label("", &"PriceLabel")
	header.add_child(_balance_label)
	root.add_child(HSeparator.new())

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	_buy_list = _page("Buy")
	_sell_list = _page("Sell")
	_vehicle_box = VBoxContainer.new()
	_vehicle_box.add_theme_constant_override(&"separation", 8)
	_sell_list.get_parent().add_child(_vehicle_box)

	var footer := UiKit.box(false, 8)
	root.add_child(footer)
	_status_label = UiKit.label("")
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status_label)
	footer.add_child(UiKit.close_row(close_requested.emit))
	_build_dialog()


## The question before a sale, over the dimmed shop.
func _build_dialog() -> void:
	_confirm_box = Control.new()
	add_child(_confirm_box)
	_confirm_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_box.add_child(UiKit.shade())
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm_box.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dialog := UiKit.panel(&"DialogPanel")
	center.add_child(dialog)
	var column := UiKit.box(true, 12)
	column.custom_minimum_size.x = 360.0
	dialog.add_child(column)
	_confirm_label = UiKit.label("", &"HeaderLabel")
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_confirm_label)
	_amount = HSlider.new()
	_amount.min_value = 1
	_amount.value_changed.connect(func(value: float) -> void:
		if _pending.has("amount") and int(_pending["amount"]) != int(value):
			request_sell(_pending["item"], int(value)))
	column.add_child(_amount)
	var actions := UiKit.box(false, 8)
	column.add_child(actions)
	actions.add_child(UiKit.badge("$", &"warning"))
	_confirm_total = UiKit.label("", &"PriceLabel")
	_confirm_total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_confirm_total)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(cancel)
	actions.add_child(cancel_button)
	var confirm_button := Button.new()
	confirm_button.name = "Confirm"
	confirm_button.text = "Confirm sale"
	confirm_button.theme_type_variation = &"AccentButton"
	confirm_button.pressed.connect(confirm)
	actions.add_child(confirm_button)
	_confirm_box.hide()


func open(value: Junkyard, by: VehicleInteraction) -> void:
	junkyard = value
	trader = by
	_opened_at = _trader_position()
	_status_label.text = ""
	_tabs.current_tab = 0
	cancel()
	if not wallet.changed.is_connected(_on_changed):
		wallet.changed.connect(_on_changed)
		inventory.slots_changed.connect(_queue_rebuild)
	if not junkyard.display_changed.is_connected(_queue_rebuild):
		junkyard.display_changed.connect(_queue_rebuild)
	_rebuild()
	is_open = true
	UiKit.fade(self, true)


func close() -> void:
	if wallet != null and wallet.changed.is_connected(_on_changed):
		wallet.changed.disconnect(_on_changed)
		inventory.slots_changed.disconnect(_queue_rebuild)
	if is_instance_valid(junkyard) and junkyard.display_changed.is_connected(_queue_rebuild):
		junkyard.display_changed.disconnect(_queue_rebuild)
	cancel()
	junkyard = null
	trader = null
	if is_open:
		is_open = false
		UiKit.fade(self, false)


## False once the junkyard is gone or the player has walked away.
func is_usable() -> bool:
	return (
		is_instance_valid(junkyard) and is_instance_valid(trader)
		and _trader_position().distance_to(_opened_at) <= MAX_DISTANCE
	)


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed(&"quit_game"):
		get_viewport().set_input_as_handled()
		if has_pending():
			cancel()
		else:
			close_requested.emit()


func _process(delta: float) -> void:
	if not is_open:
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
	return _report(junkyard.sell_items(wallet, inventory, item, amount),
		"Sold %d × %s for %s" % [amount, item.item_name, PlayerWallet.format(pays)])


func cancel() -> void:
	_pending = {}
	if _confirm_box != null:
		_confirm_box.hide()


func _ask(question: String) -> String:
	_confirm_label.text = question
	_confirm_total.text = PlayerWallet.format(pending_total())
	var held: int = inventory.count_of(_pending["item"]) if _pending.has("amount") else 1
	_amount.visible = held > 1
	_amount.max_value = held
	_amount.set_value_no_signal(int(_pending.get("amount", 1)))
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
		get_theme_color(&"good" if problem.is_empty() else &"warning", &"UI"))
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
	_title_label.text = junkyard.display_name
	_tagline_label.text = junkyard.pricing.tagline if junkyard.pricing != null else ""
	_clear(_buy_list)
	var parts := _grid(_buy_list)
	for item: ItemDefinition in junkyard.catalog.items_for_sale:
		var cost: int = junkyard.item_buy_price(item)
		if item == null or cost <= 0:
			continue
		var button := _card(parts, item, item.item_name, PlayerWallet.format(cost), -1.0, "Buy")
		button.disabled = not wallet.can_afford(cost)
		button.pressed.connect(buy.bind(item))
	if not junkyard.engine_stock.is_empty():
		_buy_list.add_child(UiKit.label("Used engines", &"HeaderLabel"))
	var engines := _grid(_buy_list)
	for index in junkyard.engine_stock.size():
		var engine: EngineDefinition = junkyard.engine_stock[index]["item"]
		var cost: int = junkyard.engine_price(index)
		var button := _card(engines, engine, engine.item_name, PlayerWallet.format(cost),
			UiKit.condition_of(engine, junkyard.engine_stock[index]["state"]), "Buy")
		button.disabled = not wallet.can_afford(cost)
		button.pressed.connect(buy_engine.bind(index))
	_rebuild_sell_list()
	_rebuild_vehicle()


## One card per kind of item (stacks over all slots added up); how many to sell
## is asked in the dialog. "Sell all scrap" on top.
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
	all_scrap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_sell_list.add_child(all_scrap)
	var cards := _grid(_sell_list)
	var kinds: Array[ItemDefinition] = []
	for slot in inventory.slot_count:
		var item: ItemDefinition = inventory.item_at(slot)
		if item is EngineDefinition:
			# Each engine is priced by the condition of its parts.
			var condition: float = UiKit.condition_of(item, inventory.state_at(slot))
			_card(cards, item, item.item_name, PlayerWallet.format(junkyard.slot_sell_price(inventory, slot)),
				condition, "Sell").pressed.connect(request_sell_slot.bind(slot))
		elif item != null and not kinds.has(item):
			kinds.append(item)
	for item: ItemDefinition in kinds:
		var held: int = inventory.count_of(item)
		var unit: int = junkyard.item_sell_price(item)
		var price: String = "Not bought here"
		if unit > 0:
			price = PlayerWallet.format(unit) + (" each" if held > 1 else "")
		var button := _card(cards, item, "%s ×%d" % [item.item_name, held] if held > 1 else item.item_name, price,
			UiKit.condition_of(item, inventory.state_at(_slot_of(item))) if held == 1 else -1.0, "Sell")
		button.disabled = unit <= 0
		button.pressed.connect(request_sell.bind(item, 1))
	if cards.get_child_count() == 0:
		_sell_list.add_child(UiKit.label("Your inventory is empty.", &"HintLabel"))
	# Drop a waiting sale the inventory no longer covers.
	if _pending.has("slot"):
		if inventory.item_at(int(_pending["slot"])) != _pending["item"]:
			cancel()
	elif _pending.has("item") and inventory.count_of(_pending["item"]) < int(_pending["amount"]):
		cancel()
	elif _pending.has("scrap") and scrap_count == 0:
		cancel()


func _slot_of(item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1


func _rebuild_vehicle() -> void:
	if not is_instance_valid(junkyard) or not is_instance_valid(trader):
		return
	_clear(_vehicle_box)
	_vehicle_box.add_child(UiKit.label("Your car", &"HeaderLabel"))
	var vehicle: Node3D = junkyard.sellable_vehicle_for(trader.get_peer_id())
	if vehicle == null:
		_hint("Park a car you own inside the red lines beside the office, get out, and sell it here.")
		_hint("Cars for sale stand in the bays between the white lines. Press %s at one to buy it; it is handed over in the red zone."
			% UiKit.key_name(&"interact"))
		return
	var problem: String = junkyard.vehicle_sale_problem(trader.get_peer_id(), vehicle)
	var parts: VehiclePartsState = VehiclePartsState.of(vehicle)
	var button := _card(_vehicle_box, null, JunkyardPriceTag._vehicle_name(vehicle),
		PlayerWallet.format(junkyard.vehicle_sell_price(vehicle)), parts.overall_condition() * 100.0 if parts != null else -1.0, "Sell car")
	button.disabled = not problem.is_empty()
	button.pressed.connect(sell_vehicle)
	if not problem.is_empty():
		_hint(problem)


func _hint(text: String) -> void:
	var hint := UiKit.label(text, &"HintLabel")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vehicle_box.add_child(hint)


## A scrolling tab; returns the list to fill.
func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override(&"margin_top", 10)
	margin.add_theme_constant_override(&"margin_right", 8)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	margin.add_child(column)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 8)
	column.add_child(list)
	return list


func _grid(list: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	list.add_child(grid)
	return grid


## An item card: icon, name, price, condition (below 0: none) and its button.
func _card(parent: Control, item: ItemDefinition, title: String, price: String, condition: float, action: String) -> Button:
	var card := UiKit.panel(&"CardPanel")
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.tooltip_text = UiKit.tooltip(title, condition, price)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var line := UiKit.box(false, 10)
	card.add_child(line)
	if item != null:
		line.add_child(UiKit.icon(item.icon, get_theme_constant(&"row_icon", &"UI")))
	var text := UiKit.box(true, 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(text)
	var name_label := UiKit.label(title)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(name_label)
	var values := UiKit.box(false, 8)
	text.add_child(values)
	values.add_child(UiKit.label(price, &"PriceLabel"))
	if condition >= 0.0:
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(56, 7)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.draw.connect(func() -> void: UiKit.draw_condition(bar, Rect2(Vector2.ZERO, bar.size), condition))
		values.add_child(bar)
		values.add_child(UiKit.label("%d%%" % roundi(condition), &"HintLabel"))
	var button := Button.new()
	button.text = action
	button.custom_minimum_size.x = 60.0
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(button)
	return button


func _clear(container: Container) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _trader_position() -> Vector3:
	if is_instance_valid(trader) and is_instance_valid(trader.player):
		return trader.player.global_position
	return Vector3.ZERO
