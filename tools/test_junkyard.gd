extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_junkyard.gd
##
## Buying and selling parts, scrap and cars at the junkyard, insufficient
## funds, a full inventory, vehicle hand-over both ways, the display/spawn
## system and item icons. Single player only.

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
	var yard := scene.get_node(^"Junkyard") as Junkyard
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
	var site: Dictionary = field.find_site("Junkyard")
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
	check(wallet.balance == 100 - plug.buy_price and _holds(inventory, plug), "spark plug paid and in inventory")
	var scrap: ItemDefinition = MetalScrapPickup.ITEM
	while inventory.try_add(scrap):
		pass
	var before: int = wallet.balance
	check(yard.buy_item(wallet, inventory, plug) == Junkyard.ERR_INVENTORY_FULL, "full inventory refuses parts")
	check(wallet.balance == before, "no money taken with a full inventory")

	# --- Selling scrap and parts ---------------------------------------------
	var scrap_slot: int = _slot_of(inventory, scrap)
	check(yard.sell_item(wallet, inventory, scrap_slot) == "", "scrap sold")
	check(inventory.item_at(scrap_slot) == null and wallet.balance == before + scrap.sell_price,
		"scrap removed and paid")
	var plug_slot: int = _slot_of(inventory, plug)
	before = wallet.balance
	check(yard.sell_item(wallet, inventory, plug_slot) == "" and wallet.balance == before + plug.sell_price,
		"part sold back")
	check(yard.sell_item(wallet, inventory, plug_slot) != "", "selling an empty slot refused")

	# --- Shop panel -----------------------------------------------------------
	player.teleport_to(yard.get_node(^"Counter").global_position + Vector3(1.2, 0.3, 0.0))
	await frames(3)
	interaction._update_offered_seat()
	check(interaction.prompt_label.text.contains("Press F to trade"), "counter offers trading")
	interaction._interact_on_foot()
	check(kit.is_shop_open(), "counter opens the shop panel")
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


func _holds(inventory: PlayerInventory, item: ItemDefinition) -> bool:
	return _slot_of(inventory, item) >= 0


func _slot_of(inventory: PlayerInventory, item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1
