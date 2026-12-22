extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_junkyard.gd
##
## Buying and selling parts, scrap and cars at the junkyard, insufficient
## funds, a full inventory, vehicle hand-over both ways, the display/spawn
## system and item icons; then the four yards on the map: placement, clean
## footprints, independent bays and timers, per-yard prices, scrap sales at
## each; the dressing of every yard (clear zones, shack, gate sign, lamps,
## seeded variation). Single player only.

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("run")


func frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", what)


func run() -> void:
	var started: int = Time.get_ticks_msec()
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var island := scene.get_node(^"IslandWorld") as IslandWorld
	var yards: Array[Junkyard] = island.junkyards
	var yard: Junkyard = yards[0]
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	var player := scene.get_node(^"Player") as PlayerController
	var kit := scene.get_node(^"PlayerCamera/Equipment") as PlayerEquipment
	var start_car := scene.get_node(^"Car") as Node3D
	var wallet: PlayerWallet = kit.wallet
	var inventory: PlayerInventory = kit.inventory
	var me: int = interaction.get_peer_id()
	await frames(30)
	print("island loaded in %d ms" % (Time.get_ticks_msec() - started))

	# --- Placement and display --------------------------------------------
	var floor_y: float = (yard.global_transform * Vector3(0, yard.floor_height, 0)).y
	var field: IslandHeightfield = (scene.get_node(^"IslandWorld") as IslandWorld).heightfield
	var site: Dictionary = field.find_site(yard.site_name)
	check(not site.is_empty(), "junkyard site in layout")
	check(Vector2(yard.global_position.x, yard.global_position.z).distance_to(
		Vector2(site["x"], site["z"])) < 0.01, "junkyard placed on its site")
	var gate: Vector3 = yard.global_transform * Vector3(34.0, yard.floor_height, 0.0)
	check(absf(field.get_surface_height(gate.x, gate.z) - floor_y) < 0.6, "gate level with the ground outside")
	check(yard.get_bay_count() == 4, "four display bays")
	for bay in yard.get_bay_count():
		var car: Node3D = yard.get_bay_vehicle(bay)
		check(car != null, "bay %d filled at start" % bay)
		if car == null:
			continue
		check(VehicleOwnership.is_for_sale(car), "bay %d car owned by the junkyard" % bay)
		check(car.get_node_or_null(^"JunkyardPriceTag") != null, "bay %d car has a price tag" % bay)
	check(VehicleOwnership.is_owned_by(start_car, me), "starting car belongs to the player")
	check(not VehicleOwnership.is_for_sale(scene.get_node(^"Rancher")), "parked world cars are unowned")

	await frames(120)
	for bay in yard.get_bay_count():
		var car: Node3D = yard.get_bay_vehicle(bay)
		if car == null:
			continue
		var spot: Vector3 = yard.get_bay_transform(bay).origin
		check(Vector2(car.global_position.x - spot.x, car.global_position.z - spot.z).length() < 0.5,
			"bay %d car stays in its bay" % bay)
		check(car.global_position.y > floor_y - 2.5 and car.global_position.y < floor_y + 0.5,
			"bay %d car rests on the yard floor (y %.2f, floor %.2f)" % [bay, car.global_position.y, floor_y])

	# A car for sale is offered for purchase, not for entry.
	var display_car: Node3D = yard.get_bay_vehicle(0)
	var tag := display_car.get_node(^"JunkyardPriceTag") as JunkyardPriceTag
	player.teleport_to((display_car.get_node(^"DriverSeat") as DriverSeat).get_exit_position())
	await frames(3)
	interaction._update_offered_seat()
	var seat: DriverSeat = interaction._find_nearest_free_seat()
	check(seat == null or seat.get_vehicle() != display_car, "seat of a car for sale is not offered")
	check(interaction.prompt_label.text.contains("Press F to buy"), "price tag offers the purchase")
	check(interaction._find_nearest_trunk() == null or interaction._find_nearest_trunk().get_parent() != display_car,
		"trunk of a car for sale is not offered")
	check(interaction._find_nearest_hood() == null or interaction._find_nearest_hood().get_parent() != display_car,
		"hood of a car for sale is not offered")

	# --- Money --------------------------------------------------------------
	check(wallet.balance == PlayerWallet.STARTING_BALANCE, "starting balance")
	check(kit._money_hud.text == PlayerWallet.format(wallet.balance), "balance shown in the HUD")
	check(not wallet.try_spend(wallet.balance + 1) and wallet.balance == PlayerWallet.STARTING_BALANCE,
		"overspending refused and balance unchanged")
	check(not wallet.add(-5), "negative add refused")
	wallet.add(250)
	check(kit._money_hud.text == "$1,750", "HUD follows the balance")

	# --- Insufficient funds for a car ----------------------------------------
	wallet.balance = 100
	interaction._interact_on_foot()
	check(VehicleOwnership.is_for_sale(display_car) and yard.get_bay_vehicle(0) == display_car,
		"car not bought without money")
	check(wallet.balance == 100, "balance unchanged after refused car purchase")
	check(interaction.message_label.text == Junkyard.ERR_FUNDS, "player told about missing money")

	# --- Parts --------------------------------------------------------------
	var plug: ItemDefinition = load("res://resources/items/parts/spark_plug.tres")
	var radiator: ItemDefinition = load("res://resources/items/parts/radiator.tres")
	wallet.balance = 100
	check(yard.buy_item(wallet, inventory, radiator) == Junkyard.ERR_FUNDS, "radiator too expensive")
	check(wallet.balance == 100 and not _holds(inventory, radiator), "nothing moved on refused part purchase")
	check(yard.buy_item(wallet, inventory, plug) == "", "spark plug bought")
	check(wallet.balance == 100 - yard.item_buy_price(plug) and _holds(inventory, plug), "spark plug paid and in inventory")
	var scrap: ItemDefinition = MetalScrapPickup.ITEM
	while inventory.try_add(scrap):
		pass
	var before: int = wallet.balance
	check(yard.buy_item(wallet, inventory, plug) == Junkyard.ERR_INVENTORY_FULL, "full inventory refuses parts")
	check(wallet.balance == before, "no money taken with a full inventory")

	# --- Selling scrap and parts ---------------------------------------------
	var scrap_slot: int = _slot_of(inventory, scrap)
	var stack: int = inventory.count_at(scrap_slot)
	check(yard.sell_item(wallet, inventory, scrap_slot) == "", "scrap sold")
	check(inventory.count_at(scrap_slot) == stack - 1 and wallet.balance == before + yard.item_sell_price(scrap),
		"one scrap taken from the stack and paid")
	var plug_slot: int = _slot_of(inventory, plug)
	before = wallet.balance
	check(yard.sell_item(wallet, inventory, plug_slot) == "" and wallet.balance == before + yard.item_sell_price(plug),
		"part sold back")
	check(yard.sell_item(wallet, inventory, plug_slot) != "", "selling an empty slot refused")

	# --- Shop panel -----------------------------------------------------------
	var vendor := yard.get_node(^"Counter/Vendor") as JunkyardVendor
	var camera := scene.get_node(^"PlayerCamera") as PlayerCamera
	player.teleport_to(yard.get_node(^"Counter").global_position + Vector3(1.2, 0.3, 0.65))
	await frames(3)
	camera.set_process(false)
	var face: Vector3 = vendor.global_position + Vector3.UP * 1.45
	camera.global_position = yard.get_node(^"Counter").global_position + yard.global_basis.x * 1.4 + Vector3.UP * 1.6
	camera.look_at(face)
	await frames(2)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("[E] Talk"), "looking at the vendor offers a talk (%s)" % interaction.prompt_label.text)
	check(not interaction.prompt_label.text.contains("trade"), "the old counter prompt is gone")
	interaction._interact_on_foot()
	check(not kit.is_shop_open(), "F does not open the shop")
	var press_e := InputEventAction.new()
	press_e.action = &"trunk_interact"
	press_e.pressed = true
	interaction._unhandled_input(press_e)
	check(kit.is_shop_open() and kit._shop_panel != null, "E at the vendor opens the shop panel")
	check((vendor.get_node(^"SpeechBubble") as Label3D).visible, "vendor says hello")
	interaction._unhandled_input(press_e)
	check(not kit.is_shop_open(), "E closes the shop again")
	interaction._unhandled_input(press_e)
	check(kit.is_shop_open(), "E reopens the shop")
	var vendor_seeds: Dictionary = {}
	for each: Junkyard in yards:
		vendor_seeds[(each.get_node(^"Counter/Vendor") as JunkyardVendor).resolved_seed] = true
	check(vendor_seeds.size() == yards.size(), "each yard has its own vendor look")
	camera.look_at(face + yard.global_basis.z * 6.0)
	await frames(1)
	interaction._update_offered_seat()
	check(not interaction.prompt_label.text.contains("[E] Talk"), "looking away drops the talk prompt")
	camera.set_process(true)
	# Head turns to a near player and idles otherwise.
	vendor.pose = &"rest"
	for i in 40:
		await process_frame
	var head := vendor.get_node(^"Torso/Head") as Node3D
	check(absf(head.rotation.y) > 0.05 or absf(head.rotation.x) > 0.05, "vendor head turns towards the player (%s)" % head.rotation)
	await process_frame
	var panel: JunkyardShopPanel = kit._shop_panel
	wallet.balance = 500
	var free_slot: int = _slot_of(inventory, null)
	check(panel.buy(plug) == "" and inventory.item_at(free_slot) == plug, "panel buys a part")
	check(panel.sell(free_slot) == "" and inventory.item_at(free_slot) == null, "panel sells an item")
	kit.close_shop()
	check(not kit.is_shop_open(), "shop closes")

	# --- Buying a car ---------------------------------------------------------
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == scrap:
			inventory.put(slot, null)
	wallet.balance = 10000
	var price: int = yard.vehicle_price(display_car)
	player.teleport_to((display_car.get_node(^"DriverSeat") as DriverSeat).get_exit_position())
	await frames(3)
	interaction._update_offered_seat()
	interaction._interact_on_foot()
	check(wallet.balance == 10000 - price, "car price deducted")
	check(VehicleOwnership.is_owned_by(display_car, me), "bought car belongs to the player")
	check(yard.get_bay_vehicle(0) == null, "bought car left its bay")
	check(display_car.get_node_or_null(^"JunkyardPriceTag") == null, "price tag removed")
	check(yard.is_in_transaction_zone(display_car.global_position), "bought car handed over in the red zone")
	await frames(90)
	check(yard.is_in_transaction_zone(display_car.global_position)
		and display_car.global_position.y > floor_y - 2.5, "bought car settled in the zone")
	player.teleport_to(display_car.get_node(^"DriverSeat").global_position)
	await frames(3)
	seat = interaction._find_nearest_free_seat()
	check(seat != null and seat.get_vehicle() == display_car, "bought car can be entered")
	var second: Node3D = yard.get_bay_vehicle(1)
	before = wallet.balance
	check(yard.buy_vehicle(wallet, me, second) != "", "no second purchase while the zone is occupied")
	check(wallet.balance == before and VehicleOwnership.is_for_sale(second), "refused purchase changes nothing")

	# --- Selling a car ----------------------------------------------------------
	var bought_seat := display_car.get_node(^"DriverSeat") as DriverSeat
	bought_seat.occupied = true
	check(yard.vehicle_sale_problem(me, display_car) != "", "occupied car cannot be sold")
	bought_seat.occupied = false
	var car_trunk := display_car.get_node(^"Trunk") as VehicleTrunk
	car_trunk.inventory.try_add(scrap)
	check(yard.vehicle_sale_problem(me, display_car) == "Empty the trunk first", "car with items cannot be sold")
	car_trunk.inventory.put(0, null)
	check(yard.vehicle_sale_problem(me, start_car) != "", "car outside the zone cannot be sold")
	check(yard.vehicle_sale_problem(me + 7, display_car) != "", "someone else's car cannot be sold")
	check(yard.sellable_vehicle_for(me) == display_car, "car in the zone offered for sale")
	before = wallet.balance
	var sell_price: int = yard.vehicle_sell_price(display_car)
	check(yard.sell_vehicle(wallet, me, display_car) == "", "car sold")
	check(wallet.balance == before + sell_price, "car sale paid")
	check(VehicleOwnership.is_for_sale(display_car), "sold car belongs to the junkyard")
	check(yard.get_bay_vehicle(0) == display_car, "sold car put into the free bay")
	check(display_car.get_node_or_null(^"JunkyardPriceTag") != null, "sold car has a price tag again")
	check(not yard.is_in_transaction_zone(display_car.global_position), "sold car left the zone")

	# Selling the starting car with every bay full scraps it.
	start_car.global_transform = yard.get_handover_transform()
	start_car.global_position.y += -1.9
	await frames(60)
	check(yard.sellable_vehicle_for(me) == start_car, "starting car offered in the zone")
	before = wallet.balance
	check(yard.sell_vehicle(wallet, me, start_car) == "", "starting car sold with all bays full")
	check(wallet.balance == before + yard.vehicle_sell_price(start_car), "starting car sale paid")
	await process_frame
	check(not is_instance_valid(start_car), "car scrapped when no bay is free")

	# --- Respawn ---------------------------------------------------------------
	yard.respawn_delay = 0.5
	player.teleport_to(yard.get_handover_transform().origin + Vector3(0, 0.3, 0))
	var bay_car: Node3D = yard.get_bay_vehicle(3)
	wallet.balance = 10000
	check(yard.buy_vehicle(wallet, me, bay_car) == "", "bay 3 car bought")
	player.teleport_to(yard.global_transform * Vector3(-20.0, 1.0, 30.0))
	await frames(90)
	var refill: Node3D = yard.get_bay_vehicle(3)
	check(refill != null and refill != bay_car and VehicleOwnership.is_for_sale(refill), "empty bay refilled")

	# Clear the handover zone before buying again at the same shop.
	bay_car.global_position = yard.global_transform * Vector3(52, 1, -60)
	await frames(3)
	await check_network(scene, island, yards, wallet, inventory, me)
	await check_decor(scene, yards)
	await check_selling(yards, kit, interaction, player, wallet, inventory)

	# --- Icons -----------------------------------------------------------------
	var items: Array[ItemDefinition] = []
	items.assign(yard.catalog.items_for_sale)
	items.append_array([scrap, load("res://resources/items/revolver.tres") as ItemDefinition])
	for item: ItemDefinition in items:
		check(item.icon != null and item.icon.resource_path.ends_with(".png"), "%s has a model icon" % item.item_name)
		if item.icon != null:
			var image: Image = item.icon.get_image()
			check(image.get_width() >= 128 and image.detect_alpha() != Image.ALPHA_NONE,
				"%s icon is a transparent render" % item.item_name)
			check(not image.is_invisible(), "%s icon is not empty" % item.item_name)

	print("junkyard test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The yards on the map: where they stand, that nothing grows or lies inside
## them, that each trades on its own and at its own prices.
func check_network(scene: Node, island: IslandWorld, yards: Array[Junkyard],
		wallet: PlayerWallet, inventory: PlayerInventory, me: int) -> void:
	var field: IslandHeightfield = island.heightfield
	var roads := IslandRoadIndex.new()
	roads.build(field)
	var spawn: Vector3 = (scene.find_child("SpawnAnchor", true, false) as Node3D).global_position
	check(yards.size() == 4, "four junkyards on the map")
	var names: Array[String] = []
	for a in yards.size():
		var yard: Junkyard = yards[a]
		check(not names.has(yard.site_name) and not field.find_site(yard.site_name).is_empty(),
			"%s has its own layout site" % yard.display_name)
		names.append(yard.site_name)
		var from_spawn: float = Vector2(yard.global_position.x - spawn.x, yard.global_position.z - spawn.z).length()
		if a == 0:
			check(from_spawn < 90.0, "%s beside the spawn" % yard.display_name)
		else:
			check(from_spawn > 900.0, "%s far from the spawn" % yard.display_name)
		for b in range(a + 1, yards.size()):
			var gap: float = Vector2(yard.global_position.x, yard.global_position.z).distance_to(
				Vector2(yards[b].global_position.x, yards[b].global_position.z))
			check(gap > 1200.0, "%s and %s far apart (%.0f m)" % [yard.display_name, yards[b].display_name, gap])
		var sign_text: String = (yard.get_node(^"Landmark/Board/Name") as Label3D).text
		check(sign_text == yard.display_name.to_upper(), "%s landmark shows its name" % yard.display_name)
		var board_top: Vector3 = (yard.get_node(^"Landmark/Board") as Node3D).global_position
		check(board_top.y - yard.global_position.y > 20.0, "%s landmark stands tall" % yard.display_name)

		# The gate opens onto a road a short, clear drive away.
		var floor_y: float = (yard.global_transform * Vector3(0, yard.floor_height, 0)).y
		var reached: float = INF
		for d in range(34, 120, 2):
			var p: Vector3 = yard.global_transform * Vector3(d, 0, 0)
			if roads.clearance(p.x, p.z) <= 0.0:
				reached = d
				break
		check(reached < 90.0, "%s gate is %.0f m from a road" % [yard.display_name, reached])
		var outside: Vector3 = yard.global_transform * Vector3(34.0, 0, 0)
		check(absf(field.get_surface_height(outside.x, outside.z) - floor_y) < 0.3,
			"%s gate level with the ground" % yard.display_name)
		var blockers: Array[String] = _driveway_blockers(yard, reached)
		check(blockers.is_empty(), "%s driveway clear %s" % [yard.display_name, blockers])
		var intruders: Array[String] = _footprint_intruders(scene, yard)
		check(intruders.is_empty(), "%s footprint free of scatter, rocks, wrecks %s" % [yard.display_name, intruders])
		for bay in yard.get_bay_count():
			check(yard.get_bay_vehicle(bay) != null, "%s bay %d filled" % [yard.display_name, bay])

	# Prices follow each yard's multipliers.
	var scrap: ItemDefinition = MetalScrapPickup.ITEM
	var central: Junkyard = yards[0]
	var dry: Junkyard = yards[1]
	var ridge: Junkyard = yards[2]
	var dune: Junkyard = yards[3]
	check(dry.item_sell_price(scrap) == 35 and central.item_sell_price(scrap) == 25
		and ridge.item_sell_price(scrap) == 21 and dune.item_sell_price(scrap) == 24,
		"scrap price per yard (35 / 25 / 21 / 24)")
	# Whatever one yard sells, no yard buys back for as much.
	var dearest_offer: bool = true
	for item: ItemDefinition in central.catalog.items_for_sale:
		for seller: Junkyard in yards:
			for buyer: Junkyard in yards:
				dearest_offer = dearest_offer and buyer.item_sell_price(item) < seller.item_buy_price(item)
	check(dearest_offer, "no profit from hauling new parts between yards")
	var sample: Node3D = ridge.get_bay_vehicle(0)
	# Multipliers only: the sample with intact engine parts (part wear is
	# covered by test_vehicle_parts).
	var sample_parts := VehiclePartsState.of(sample)
	if sample_parts != null:
		for slot: VehiclePartSlot in sample_parts.get_slots():
			sample_parts.set_condition(slot.id, 100.0)
	check(ridge.vehicle_price(sample) == roundi(ridge.catalog.vehicle_buy_price(sample) * 0.8),
		"Ridge Pass sells cars 20% cheaper")
	check(central.vehicle_price(sample) == roundi(central.catalog.vehicle_buy_price(sample) * 1.1),
		"Route 9 prices the same car higher")

	# Scrap sells at every yard for that yard's price.
	for yard: Junkyard in yards:
		for slot in inventory.slot_count:
			inventory.put(slot, null)
		check(inventory.try_add(scrap), "scrap in inventory for %s" % yard.display_name)
		var before: int = wallet.balance
		check(yard.sell_item(wallet, inventory, _slot_of(inventory, scrap)) == "", "scrap sold at %s" % yard.display_name)
		check(wallet.balance == before + yard.item_sell_price(scrap) and not _holds(inventory, scrap),
			"%s paid %s for scrap" % [yard.display_name, PlayerWallet.format(yard.item_sell_price(scrap))])

	# Each yard trades only its own cars, with its own red zone and timers.
	wallet.balance = 20000
	var central_car: Node3D = central.get_bay_vehicle(1)
	check(ridge.buy_vehicle(wallet, me, central_car) != "" and VehicleOwnership.is_for_sale(central_car),
		"a yard cannot sell another yard's car")
	central.respawn_delay = 0.5
	ridge.respawn_delay = 0.5
	check(central.buy_vehicle(wallet, me, central_car) == "", "car bought at Route 9")
	check(central.is_in_transaction_zone(central_car.global_position)
		and not ridge.is_in_transaction_zone(central_car.global_position), "handed over in Route 9's own red zone")
	check(ridge.vehicles_in_transaction_zone().is_empty() and ridge.get_bay_vehicle(1) != null,
		"Ridge Pass zone and bays untouched")
	check(ridge.sellable_vehicle_for(me) == null and central.sellable_vehicle_for(me) == central_car,
		"only the yard holding the car offers to buy it")
	check(ridge.buy_vehicle(wallet, me, ridge.get_bay_vehicle(2)) == "", "Ridge Pass sells while Route 9's zone is full")
	var player := scene.get_node(^"Player") as PlayerController
	player.teleport_to(spawn + Vector3(0, 1, 0))
	await frames(60)
	check(central.get_bay_vehicle(1) != null and ridge.get_bay_vehicle(2) != null, "each yard restocks its own bay")


## Static colliders and areas on the way from the gate to the road.
## The dressing: nothing solid in the clear zones, the shack holds the counter,
## Selling at every yard: amounts from stacks, the price per item and the total
## before confirming, nothing changes before confirm or after cancel, all scrap
## at once at the yard's scrap price, parts in quantity.
func check_selling(yards: Array[Junkyard], kit: PlayerEquipment, interaction: VehicleInteraction,
		player: PlayerController, wallet: PlayerWallet, inventory: PlayerInventory) -> void:
	var scrap: ItemDefinition = MetalScrapPickup.ITEM
	var plug: ItemDefinition = load("res://resources/items/parts/spark_plug.tres")
	for yard: Junkyard in yards:
		var name: String = yard.display_name
		for slot in inventory.slot_count:
			inventory.put(slot, null)
		inventory.put(0, scrap, 20)
		inventory.put(1, scrap, 4)
		inventory.put(2, plug)
		inventory.put(3, plug)
		wallet.balance = 1000
		player.teleport_to(yard.get_node(^"Counter").global_position + Vector3(1.2, 0.3, 0.65))
		await frames(3)
		kit.open_shop(yard, interaction)
		await process_frame
		await process_frame
		var panel: JunkyardShopPanel = kit._shop_panel
		check(kit.is_shop_open() and panel.junkyard == yard, "%s shop open" % name)
		var unit: int = yard.item_sell_price(scrap)
		check(unit == JunkyardPricing.apply(scrap.sell_price, yard.pricing.scrap_sell_multiplier if yard.pricing else 1.0),
			"%s scrap price follows its multiplier ($%d)" % [name, unit])
		# The sell list: one row per kind with the total held, a Sell all scrap button with its value.
		var all_button := panel._sell_list.get_node_or_null(^"SellAllScrap") as Button
		check(all_button != null and not all_button.disabled and all_button.text.contains("24")
			and all_button.text.contains(PlayerWallet.format(unit * 24)), "%s offers Sell all scrap (24 for %s)" % [name, PlayerWallet.format(unit * 24)])
		panel.request_sell(plug, 1)
		check(panel._amount.max_value == 2, "%s dialog offers both plugs" % name)
		panel.request_sell(scrap, 1)
		check(panel._amount.visible and panel._amount.max_value == 24, "%s dialog offers all 24 scrap" % name)
		panel._amount.value = 5
		check(panel.pending_total() == unit * 5 and wallet.balance == 1000, "%s slider sets the amount, nothing sold yet" % name)
		panel.cancel()
		# Asking shows price per item and total; nothing changes yet.
		var question: String = panel.request_sell(scrap, 7)
		check(question.contains("7 × Metal Scrap") and question.contains(PlayerWallet.format(unit) + " each")
			and question.contains(PlayerWallet.format(unit * 7)), "%s confirmation shows %s each and %s total" % [name, PlayerWallet.format(unit), PlayerWallet.format(unit * 7)])
		check(panel.has_pending() and panel.pending_total() == unit * 7 and panel._confirm_box.visible, "%s sale waits for confirmation" % name)
		check(wallet.balance == 1000 and inventory.count_of(scrap) == 24, "%s nothing sold before confirming" % name)
		panel.cancel()
		check(not panel.has_pending() and wallet.balance == 1000 and inventory.count_of(scrap) == 24, "%s cancel keeps everything" % name)
		panel.request_sell(scrap, 7)
		check(panel.confirm() == "" and wallet.balance == 1000 + unit * 7 and inventory.count_of(scrap) == 17,
			"%s 7 scrap sold from the stacks" % name)
		check(inventory.count_at(1) == 0 and inventory.count_at(0) == 17, "%s smaller stack used up first" % name)
		check(panel.request_sell(scrap, 99).contains("17 × Metal Scrap"), "%s amount clamped to what is held" % name)
		panel.cancel()
		check(yard.sell_items(wallet, inventory, scrap, 18) != "" and inventory.count_of(scrap) == 17, "%s selling more than held refused" % name)
		# Parts in quantity.
		var part_unit: int = yard.item_sell_price(plug)
		var before: int = wallet.balance
		panel.request_sell(plug, 2)
		check(panel.pending_total() == part_unit * 2 and panel.confirm() == "" and wallet.balance == before + part_unit * 2
			and inventory.count_of(plug) == 0, "%s two spark plugs sold at %s each" % [name, PlayerWallet.format(part_unit)])
		# Sell all scrap.
		inventory.put(2, scrap, 5)
		before = wallet.balance
		var ask: String = panel.request_sell_all_scrap()
		check(ask.contains("22 × Metal Scrap") and ask.contains(PlayerWallet.format(unit * 22)) and wallet.balance == before,
			"%s Sell all scrap asks first (22 for %s)" % [name, PlayerWallet.format(unit * 22)])
		check(panel.confirm() == "" and wallet.balance == before + unit * 22 and inventory.count_of(scrap) == 0,
			"%s all scrap sold" % name)
		await process_frame
		await process_frame
		all_button = panel._sell_list.get_node_or_null(^"SellAllScrap") as Button
		check(all_button != null and all_button.disabled, "%s Sell all scrap disabled without scrap" % name)
		check(panel.request_sell_all_scrap() != "" and not panel.has_pending(), "%s no scrap, nothing to confirm" % name)
		kit.close_shop()
	# A sale waiting at one yard does not survive closing the panel.
	inventory.put(0, scrap, 3)
	kit.open_shop(yards[0], interaction)
	await process_frame
	(kit._shop_panel as JunkyardShopPanel).request_sell(scrap, 3)
	kit.close_shop()
	check(not (kit._shop_panel as JunkyardShopPanel).has_pending() and inventory.count_of(scrap) == 3, "closing drops the waiting sale")


## The dressing: nothing solid in the clear zones, the shack holds the counter,
## the gate shows the yard's name, lamps follow the sun, every yard differs and
## the same seed builds the same yard.
func check_decor(scene: Node, yards: Array[Junkyard]) -> void:
	var space := yards[0].get_world_3d().direct_space_state
	var corners: Dictionary = {}
	var palettes: Dictionary = {}
	for yard: Junkyard in yards:
		var decor := yard.get_node_or_null(^"Decor") as JunkyardDecor
		check(decor != null, "%s has dressing" % yard.display_name)
		if decor == null:
			continue
		check(decor.layout_problems().is_empty(), "%s dressing outside clear zones %s" % [yard.display_name, decor.layout_problems()])
		corners[decor.crane_corner] = true
		palettes[decor._palette] = true
		# Physics agrees: no dressing collider in a clear zone.
		var body := decor.get_node(^"DecorCollision") as CollisionObject3D
		var blocked: Array[String] = []
		for zone: Rect2 in JunkyardDecor.CLEAR_ZONES:
			var query := PhysicsShapeQueryParameters3D.new()
			var box := BoxShape3D.new()
			var inner := zone.grow(-0.05)
			box.size = Vector3(inner.size.x, 3.0, inner.size.y)
			query.shape = box
			var center := Vector3(inner.get_center().x, JunkyardDecor.FLOOR_Y + 1.6, inner.get_center().y)
			query.transform = yard.global_transform * Transform3D(Basis.IDENTITY, center)
			for hit: Dictionary in space.intersect_shape(query, 16):
				if hit["collider"] == body:
					blocked.append(str(zone))
		check(blocked.is_empty(), "%s clear zones free of dressing colliders %s" % [yard.display_name, blocked])
		# The counter and vendor stand in the hall, the doorway is open and the
		# vendor is in plain view through the big window.
		var counter := yard.get_node(^"Counter") as Node3D
		var vendor_at := (yard.get_node(^"Counter/Vendor") as Node3D).global_position
		var local_vendor: Vector3 = yard.global_transform.affine_inverse() * vendor_at
		check(JunkyardDecor.SHACK.has_point(Vector2(counter.position.x, counter.position.z))
			and JunkyardDecor.SHACK.has_point(Vector2(local_vendor.x, local_vendor.z)), "%s counter and vendor inside the hall" % yard.display_name)
		var door := PhysicsShapeQueryParameters3D.new()
		var door_box := BoxShape3D.new()
		door_box.size = Vector3(1.4, 1.8, 1.1)
		door.shape = door_box
		door.transform = yard.global_transform * Transform3D(Basis.IDENTITY,
			Vector3(JunkyardDecor.SHACK.end.x, 1.2, (JunkyardDecor.SHACK_DOOR.x + JunkyardDecor.SHACK_DOOR.y) * 0.5))
		check(space.intersect_shape(door, 4).is_empty(), "%s office doorway open" % yard.display_name)
		var sight := PhysicsRayQueryParameters3D.create(yard.global_transform * Vector3(-5.0, 1.8, local_vendor.z),
			vendor_at + Vector3.UP * 1.5)
		check(space.intersect_ray(sight).is_empty(), "%s vendor visible through the window from the yard" % yard.display_name)
		check(yard.get_node(^"Model").find_child("Building", true, false) == null, "%s old orange building removed" % yard.display_name)
		var title := decor.get_node(^"RoofTitle") as Label3D
		check(title.text.begins_with("JUNKYARD") and (decor.get_node(^"RoofName") as Label3D).text == yard.display_name.to_upper(),
			"%s roof sign with the yard's name" % yard.display_name)
		check(decor.get_node_or_null(^"RouteSign") != null and decor.get_node_or_null(^"StopSign") != null, "%s route and stop signs" % yard.display_name)
		check(int(decor.instance_counts.get("Crate", 0)) >= 4 and int(decor.instance_counts.get("Pallet", 0)) == 2, "%s crates on pallets are multimeshes" % yard.display_name)
		# Gate sign, walls, piles, details with visibility ranges, dirt floor.
		check((decor.get_node(^"GateTitle") as Label3D).text == "JUNKYARD", "%s gate says JUNKYARD" % yard.display_name)
		check((decor.get_node(^"GateName") as Label3D).text == yard.display_name.to_upper(), "%s gate shows its name" % yard.display_name)
		var sheets := decor.get_node(^"Sheets") as MeshInstance3D
		check(sheets.mesh.surface_get_array_len(0) / 3 > 5000, "%s walls clad in sheets" % yard.display_name)
		var crane := decor.get_node(^"Crane") as MeshInstance3D
		check(crane.get_aabb().size.y > 15.0, "%s has a tall crane" % yard.display_name)
		var wrecks: int = 0
		var kinds: Dictionary = {}
		for key: String in decor.instance_counts:
			var kind: String = key.rstrip("0123456789")
			kinds[kind] = int(kinds.get(kind, 0)) + int(decor.instance_counts[key])
		check(int(kinds.get("Wreck", 0)) >= 20 and int(kinds.get("Tires", 0)) >= 10 and int(kinds.get("Barrel", 0)) >= 5
			and int(kinds.get("Junk", 0)) >= 10 and int(kinds.get("Oil", 0)) >= 5,
			"%s has wreck piles, tyres, barrels, junk and oil %s" % [yard.display_name, kinds])
		var unranged: Array[String] = []
		for node: Node in decor.find_children("*", "MultiMeshInstance3D", false, false):
			if (node as GeometryInstance3D).visibility_range_end <= 0.0:
				unranged.append(str(node.name))
		check(unranged.is_empty(), "%s details have visibility ranges %s" % [yard.display_name, unranged])
		var floor_mesh := yard.get_node(^"Model").find_child("Cube", true, false) as MeshInstance3D
		check(floor_mesh.get_surface_override_material(0) is ShaderMaterial, "%s has a dirt floor" % yard.display_name)

	check(corners.size() > 1, "crane corners vary between yards")
	check(palettes.size() == yards.size(), "each yard has its own palette")
	var a := yards[0].get_node(^"Decor") as JunkyardDecor
	var b := yards[1].get_node(^"Decor") as JunkyardDecor
	check(a.footprints != b.footprints, "yards are laid out differently")
	# Same seed, same yard.
	var copy := (load("res://scenes/junkyard/junkyard.tscn") as PackedScene).instantiate() as Junkyard
	copy.site_name = yards[0].site_name
	copy.display_name = yards[0].display_name
	copy.auto_start = false
	copy.position = Vector3(0, -800, 0)
	scene.add_child(copy)
	var twin := copy.get_node(^"Decor") as JunkyardDecor
	check(twin.footprints == a.footprints and twin.instance_counts == a.instance_counts, "same seed builds the same yard")
	copy.queue_free()
	# Lamps follow the sun.
	var atmosphere: Node = null
	for node: Node in scene.find_children("*", "WorldEnvironment", true, false):
		if "sun_elevation_degrees" in node:
			atmosphere = node
	check(atmosphere != null, "atmosphere found")
	if atmosphere != null:
		var day: float = atmosphere.get("sun_elevation_degrees")
		a.update_lamps()
		check(not a.is_lit() and a.lamps.size() >= 6 and not a.lamps[0].visible, "lamps off by day")
		atmosphere.set("sun_elevation_degrees", -8.0)
		a.update_lamps()
		check(a.is_lit() and a.lamps.all(func(lamp: Light3D) -> bool: return lamp.visible), "lamps on at night")
		atmosphere.set("sun_elevation_degrees", day)
		a.update_lamps()
		check(not a.is_lit(), "lamps off again")
	await frames(2)


func _driveway_blockers(yard: Junkyard, length: float) -> Array[String]:
	var found: Array[String] = []
	var space := yard.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 1.6, 6.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	for d in range(34, int(minf(length, 120.0)), 3):
		var p: Vector3 = yard.global_transform * Vector3(d, 0, 0)
		var ground: float = yard.global_position.y + yard.floor_height
		query.transform = Transform3D(yard.global_basis, Vector3(p.x, ground + 1.3, p.z))
		for hit: Dictionary in space.intersect_shape(query, 8):
			var body: Object = hit["collider"]
			if body is Node and not (body as Node).has_meta(TireSurface.SURFACE_KEY) and not yard.is_ancestor_of(body):
				found.append(str((body as Node).name))
	return found


## Scatter instances, rocks, wrecks and props inside the yard walls.
func _footprint_intruders(scene: Node, yard: Junkyard) -> Array[String]:
	var found: Array[String] = []
	var to_yard: Transform3D = yard.global_transform.affine_inverse()
	var inside := func(point: Vector3) -> bool:
		var local: Vector3 = to_yard * point
		return absf(local.x) < 32.5 and absf(local.z) < 45.0 and local.y > -3.0 and local.y < 12.0
	var bounds := AABB(yard.global_position - Vector3(60, 15, 60), Vector3(120, 40, 120))
	for node: Node in scene.find_children("*", "MultiMeshInstance3D", true, false):
		var multi := node as MultiMeshInstance3D
		if multi.multimesh == null or yard.is_ancestor_of(multi):
			continue
		if not (multi.global_transform * multi.get_aabb()).intersects(bounds):
			continue
		for i in multi.multimesh.visible_instance_count if multi.multimesh.visible_instance_count >= 0 else multi.multimesh.instance_count:
			var placed: Transform3D = multi.multimesh.get_instance_transform(i)
			# The headless renderer keeps no instance data (identity): skip, the
			# exclusion mask below covers that case.
			if placed == Transform3D.IDENTITY or placed.basis.determinant() == 0.0:
				continue
			if inside.call(multi.global_transform * placed.origin):
				found.append(str(multi.get_parent().name, "/", multi.name))
				break
	# Scatter, props, wrecks and details skip the camp mask: it must cover the yard.
	var field: IslandHeightfield = (scene.get_node(^"IslandWorld") as IslandWorld).heightfield
	for gx in 13:
		for gz in 17:
			var point: Vector3 = yard.global_transform * Vector3(lerpf(-32.5, 32.5, gx / 12.0), 0.0, lerpf(-45.0, 45.0, gz / 16.0))
			if not field.is_in_camp(point.x, point.z):
				found.append("mask gap at %s" % point)
	for node: Node in scene.find_children("*", "CollisionObject3D", true, false):
		var body := node as CollisionObject3D
		if body is RigidBody3D or body is CharacterBody3D or yard.is_ancestor_of(body) or body.has_meta(TireSurface.SURFACE_KEY):
			continue
		# Parts of a car (e.g. its engine part slots) move with the car.
		if body.get_parent() != null and body.get_parent().get_parent() is RigidBody3D:
			continue
		if body.collision_layer == TireSurface.QUERY_LAYER:
			continue
		if inside.call(body.global_position):
			found.append(str(body.name))
	return found


func _holds(inventory: PlayerInventory, item: ItemDefinition) -> bool:
	return _slot_of(inventory, item) >= 0


func _slot_of(inventory: PlayerInventory, item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1
