class_name Junkyard
extends Node3D
## The junkyard: its model and collision, the vehicle transaction zone, the four
## display bays and every trade made there.
##
## Layout (model space, measured from the ground texture of the model):
## - The red-outlined area beside the office is the transaction zone. A player
##   parks a car there to sell it, and bought cars are handed over there.
## - The two white lines on each side of the driveway make four lanes, the
##   display bays. Each holds at most one car for sale; empty bays are refilled
##   from the catalog after `respawn_delay`.
##
## Every trade is a method here that checks everything first and changes state
## only when it succeeds, and returns "" or the reason it was refused. No
## networking exists yet: with one, these would run on the authority and the
## wallet, inventory slots and vehicle owner/transform would be replicated.
##
## Any number of junkyards can stand on the map. Each instance owns its bays,
## red zone, counter and restock timers; the wallet, vehicle ownership and the
## catalog are shared, and `pricing` scales the catalog for this yard only.

signal vehicle_bought(vehicle: Node3D, buyer_id: int)
signal vehicle_sold(vehicle: Node3D, seller_id: int)
signal display_changed

const GROUP: StringName = &"junkyards"
const WORLD_MASK: int = 1
## Nothing of a yard is drawn beyond this, in m.
const VIEW_DISTANCE: float = 1800.0
const ERR_FUNDS: String = "Not enough money"
const ERR_INVENTORY_FULL: String = "Inventory full"

const DEFAULT_CATALOG: String = "res://resources/economy/junkyard_catalog.tres"

## Loaded at run time when empty: a preload here would form a load cycle with
## the item resources (ItemDefinition -> PlayerCamera -> ... -> Junkyard).
@export var catalog: JunkyardCatalog
## Price multipliers for this yard. Empty: catalog prices.
@export var pricing: JunkyardPricing
## A car on display costs at least this times the best price any yard pays for it.
@export_range(1.0, 3.0, 0.01) var dealer_markup: float = 1.25
## The layout site (`data/island_layout.json`) IslandWorld places this yard on.
@export var site_name: String = ""
## Shown on the yard's landmark sign and at its counter.
@export var display_name: String = "Junkyard"
## Fill the bays on the first frame. IslandWorld places the junkyard before that.
@export var auto_start: bool = true
## Seconds before an emptied bay gets a new car.
@export_range(0.0, 3600.0, 1.0, "suffix:s") var respawn_delay: float = 90.0
## No car appears in a bay while a player is closer than this, in m.
@export_range(0.0, 200.0, 1.0, "suffix:m") var respawn_clear_distance: float = 12.0
## Seed for the cars on display; 0 picks a random one.
@export var display_seed: int = 0

@export_group("Zones")
## The red-outlined transaction zone in model space (y is ignored).
@export var transaction_zone: AABB = AABB(Vector3(-10.9, -1.0, -31.8), Vector3(10.4, 6.0, 22.6))
## Top of the yard floor in model space.
@export var floor_height: float = 0.15

## Bay index -> vehicle on display there (or null).
var _bays: Array[Node3D] = []
var _bay_markers: Array[Marker3D] = []
## Bay index -> time left until refill, or -1 while not waiting.
var _refill: PackedFloat32Array = PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _started: bool = false
## Used engines on offer: [{"item": EngineDefinition, "state": Dictionary}].
var engine_stock: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(GROUP)
	if Engine.is_editor_hint():
		return
	if catalog == null:
		catalog = load(DEFAULT_CATALOG) as JunkyardCatalog
	for marker: Node in $Bays.get_children():
		if marker is Marker3D:
			_bay_markers.append(marker)
	_bays.resize(_bay_markers.size())
	_refill.resize(_bay_markers.size())
	_refill.fill(-1.0)
	_build_collision()
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if part.visibility_range_end == 0.0:
			part.visibility_range_end = VIEW_DISTANCE
	if display_seed != 0:
		_rng.seed = display_seed
	else:
		_rng.randomize()
	for item: EngineDefinition in catalog.engines_for_sale:
		engine_stock.append({"item": item, "state": item.used_state(_rng)})
	var sign_label := get_node_or_null(^"Landmark/Board/Name") as Label3D
	if sign_label != null:
		sign_label.text = display_name.to_upper()
	if auto_start:
		start.call_deferred()


## Fills every bay. Called once, after the junkyard has been placed.
func start() -> void:
	if _started:
		return
	_started = true
	for index in _bays.size():
		spawn_display_vehicle(index)


func _physics_process(delta: float) -> void:
	for index in _bays.size():
		if is_instance_valid(_bays[index]):
			continue
		_bays[index] = null
		if _refill[index] < 0.0:
			if _started:
				_refill[index] = respawn_delay
			continue
		_refill[index] -= delta
		if _refill[index] <= 0.0 and _bay_clear_of_players(index):
			spawn_display_vehicle(index)


# --- Zones ------------------------------------------------------------------

func get_bay_count() -> int:
	return _bay_markers.size()


func get_bay_vehicle(index: int) -> Node3D:
	if index < 0 or index >= _bays.size() or not is_instance_valid(_bays[index]):
		return null
	return _bays[index]


func get_bay_transform(index: int) -> Transform3D:
	return _bay_markers[index].global_transform


func get_handover_transform() -> Transform3D:
	return ($HandoverSpot as Marker3D).global_transform


func is_in_transaction_zone(point: Vector3) -> bool:
	var local: Vector3 = global_transform.affine_inverse() * point
	return (
		local.x >= transaction_zone.position.x and local.x <= transaction_zone.end.x
		and local.z >= transaction_zone.position.z and local.z <= transaction_zone.end.z
	)


## Every vehicle with a driver's seat whose origin is in the transaction zone.
func vehicles_in_transaction_zone() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(DriverSeat.GROUP):
		var seat := node as DriverSeat
		var vehicle: Node3D = seat.get_vehicle() if seat != null else null
		if vehicle != null and not result.has(vehicle) and is_in_transaction_zone(vehicle.global_position):
			result.append(vehicle)
	return result


## The car `peer_id` could sell now: theirs and in the zone. Null otherwise.
func sellable_vehicle_for(peer_id: int) -> Node3D:
	for vehicle: Node3D in vehicles_in_transaction_zone():
		if VehicleOwnership.is_owned_by(vehicle, peer_id):
			return vehicle
	return null


# --- Item trades ------------------------------------------------------------

## Sells `item` to the player. Returns "" on success, otherwise the reason.
func buy_item(wallet: PlayerWallet, inventory: PlayerInventory, item: ItemDefinition) -> String:
	if wallet == null or inventory == null or item == null:
		return "Nothing to buy"
	var price: int = item_buy_price(item)
	if price <= 0 or not catalog.items_for_sale.has(item):
		return "%s is not for sale" % item.item_name
	if inventory.space_for(item) < 1:
		return ERR_INVENTORY_FULL
	if not wallet.try_spend(price):
		return ERR_FUNDS
	if not inventory.try_add(item):
		wallet.add(price)
		return ERR_INVENTORY_FULL
	return ""


## Buys `amount` items from the stack in `slot` from the player.
func sell_item(wallet: PlayerWallet, inventory: PlayerInventory, slot: int, amount: int = 1) -> String:
	if wallet == null or inventory == null:
		return "Nothing to sell"
	var item: ItemDefinition = inventory.item_at(slot)
	if item == null or amount < 1:
		return "Nothing to sell"
	if inventory.count_at(slot) < amount:
		return "You only have %d" % inventory.count_at(slot)
	var price: int = slot_sell_price(inventory, slot)
	if price <= 0:
		return "The junkyard does not buy %s" % item.item_name
	inventory.remove(slot, amount)
	wallet.add(price * amount)
	return ""


## What this yard pays for one item from `slot`, by its state (an engine's
## part conditions).
func slot_sell_price(inventory: PlayerInventory, slot: int) -> int:
	var item: ItemDefinition = inventory.item_at(slot)
	if item == null:
		return 0
	return roundi(item_sell_price(item) * item.price_factor(inventory.state_at(slot)))


## Buys `amount` of `item` from the player, taken from any of their stacks
## (smallest first). All or nothing.
func sell_items(wallet: PlayerWallet, inventory: PlayerInventory, item: ItemDefinition, amount: int) -> String:
	if wallet == null or inventory == null or item == null or amount < 1:
		return "Nothing to sell"
	var held: int = inventory.count_of(item)
	if held < amount:
		return "You only have %d" % held
	if item_sell_price(item) <= 0:
		return "The junkyard does not buy %s" % item.item_name
	var left: int = amount
	var pays: int = 0
	for slot: int in _slots_smallest_first(inventory, item):
		var price: int = slot_sell_price(inventory, slot)
		var taken: int = inventory.remove(slot, left)
		pays += price * taken
		left -= taken
		if left == 0:
			break
	wallet.add(pays)
	return ""


## What selling `amount` of `item` pays here.
func sell_quote(item: ItemDefinition, amount: int) -> int:
	return item_sell_price(item) * maxi(amount, 0)


## Every scrap item the player holds, with its count.
func scrap_in(inventory: PlayerInventory) -> Dictionary:
	var found: Dictionary = {}
	if inventory == null:
		return found
	for slot in inventory.slot_count:
		var item: ItemDefinition = inventory.item_at(slot)
		if item != null and item.is_scrap:
			found[item] = int(found.get(item, 0)) + inventory.count_at(slot)
	return found


## What all the player's scrap is worth here.
func scrap_quote(inventory: PlayerInventory) -> int:
	var total: int = 0
	var found: Dictionary = scrap_in(inventory)
	for item: ItemDefinition in found:
		total += sell_quote(item, int(found[item]))
	return total


## Buys all the player's scrap.
func sell_all_scrap(wallet: PlayerWallet, inventory: PlayerInventory) -> String:
	var found: Dictionary = scrap_in(inventory)
	if wallet == null or found.is_empty():
		return "You have no scrap"
	for item: ItemDefinition in found:
		var problem: String = sell_items(wallet, inventory, item, int(found[item]))
		if not problem.is_empty():
			return problem
	return ""


# --- Engines ----------------------------------------------------------------

## What the used engine at `index` in `engine_stock` costs, by its parts.
func engine_price(index: int) -> int:
	if index < 0 or index >= engine_stock.size():
		return 0
	var offer: Dictionary = engine_stock[index]
	var item: EngineDefinition = offer["item"]
	return roundi(item_buy_price(item) * item.price_factor(offer["state"]))


## Sells the used engine at `index`. It goes into the inventory, or, when that
## is full, onto the ground in the red zone. Another used engine of the same
## type takes its place on offer.
func buy_engine(wallet: PlayerWallet, inventory: PlayerInventory, index: int) -> String:
	if wallet == null or inventory == null or index < 0 or index >= engine_stock.size():
		return "Nothing to buy"
	var offer: Dictionary = engine_stock[index]
	var item: EngineDefinition = offer["item"]
	if not wallet.try_spend(engine_price(index)):
		return ERR_FUNDS
	if not inventory.try_add(item, 1, offer["state"]):
		drop_in_transaction_zone(item, offer["state"])
	engine_stock[index] = {"item": item, "state": item.used_state(_rng)}
	return ""


## Puts `item` down as a pickup at the handover spot in the red zone.
func drop_in_transaction_zone(item: ItemDefinition, state: Dictionary) -> PartPickup:
	var pickup := PartPickup.new()
	pickup.item = item
	pickup.state = state
	pickup.name = "Bought%s" % item.resource_path.get_file().get_basename().to_pascal_case()
	add_child(pickup, true)
	var spot: Transform3D = get_handover_transform()
	# Beside the handover spot, so a car delivered there does not land on it.
	pickup.global_position = spot.origin + spot.basis.x.normalized() * 3.0 + Vector3.UP * 0.1
	return pickup


func _slots_smallest_first(inventory: PlayerInventory, item: ItemDefinition) -> Array[int]:
	var slots: Array[int] = []
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			slots.append(slot)
	slots.sort_custom(func(a: int, b: int) -> bool: return inventory.count_at(a) < inventory.count_at(b))
	return slots


# --- Vehicle trades ---------------------------------------------------------

## What this yard charges for `item`; 0 when it does not sell it.
func item_buy_price(item: ItemDefinition) -> int:
	if item == null:
		return 0
	return JunkyardPricing.apply(item.buy_price, pricing.item_buy_multiplier if pricing else 1.0)


## What this yard pays for `item`; 0 when it does not buy it.
func item_sell_price(item: ItemDefinition) -> int:
	if item == null:
		return 0
	var multiplier: float = 1.0
	if pricing != null:
		multiplier = pricing.scrap_sell_multiplier if item.is_scrap else pricing.item_sell_multiplier
	return JunkyardPricing.apply(item.sell_price, multiplier)


## What a car on display costs: like the sale price, by the condition of its
## engine parts, with the dealer's markup on top. Never below what any yard
## would pay for it times `dealer_markup`, so buying and selling straight
## away never makes money.
func vehicle_price(vehicle: Node3D) -> int:
	var parts: VehiclePartsState = VehiclePartsState.of(vehicle)
	var multiplier: float = pricing.vehicle_buy_multiplier if pricing else 1.0
	if parts != null:
		multiplier *= parts.value_factor()
	var price: int = JunkyardPricing.apply(catalog.vehicle_buy_price(vehicle), multiplier)
	var best_offer: int = vehicle_sell_price(vehicle)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			var yard := node as Junkyard
			if yard != null and yard.catalog != null:
				best_offer = maxi(best_offer, yard.vehicle_sell_price(vehicle))
	return maxi(price, ceili(best_offer * dealer_markup))


## What the yard pays for a car: worn or missing engine parts lower it
## (VehiclePartsState.value_factor, 1.0 for a perfect car).
func vehicle_sell_price(vehicle: Node3D) -> int:
	var parts: VehiclePartsState = VehiclePartsState.of(vehicle)
	var multiplier: float = pricing.vehicle_sell_multiplier if pricing else 1.0
	if parts != null:
		multiplier *= parts.value_factor()
	return JunkyardPricing.apply(catalog.vehicle_sell_price(vehicle), multiplier)


## A stable number per yard for anything that should differ between yards
## but stay the same every session (props, layout variation).
func get_variation_seed() -> int:
	return hash(site_name if not site_name.is_empty() else String(name))


## Sells a displayed car to `buyer_id`, who pays from `wallet`. The car leaves
## its bay and is handed over in the transaction zone.
func buy_vehicle(wallet: PlayerWallet, buyer_id: int, vehicle: Node3D) -> String:
	var bay: int = _bays.find(vehicle)
	if vehicle == null or bay < 0 or not VehicleOwnership.is_for_sale(vehicle):
		return "That car is not for sale"
	if wallet == null or buyer_id <= 0:
		return "Nobody to sell to"
	if not vehicles_in_transaction_zone().is_empty():
		return "Clear the transaction zone first"
	var price: int = vehicle_price(vehicle)
	if not wallet.try_spend(price):
		return ERR_FUNDS

	_bays[bay] = null
	_refill[bay] = respawn_delay
	_remove_price_tag(vehicle)
	VehicleOwnership.set_owner_id(vehicle, buyer_id)
	_move_vehicle(vehicle, get_handover_transform())
	vehicle_bought.emit(vehicle, buyer_id)
	display_changed.emit()
	return ""


## Why `vehicle` cannot be sold by `seller_id` now, or "" when it can.
func vehicle_sale_problem(seller_id: int, vehicle: Node3D) -> String:
	if vehicle == null:
		return "Park your car in the red zone to sell it"
	if not VehicleOwnership.is_owned_by(vehicle, seller_id):
		return "That is not your car"
	if not is_in_transaction_zone(vehicle.global_position):
		return "Park the car in the red zone"
	var seat := _seat_of(vehicle)
	if seat != null and seat.occupied:
		return "Get out of the car first"
	if seat != null and seat.get_speed_kmh() > 2.0:
		return "The car must be stationary"
	if _is_towed(vehicle):
		return "Detach the tow bar first"
	var trunk := _trunk_of(vehicle)
	if trunk != null and trunk.inventory != null:
		for slot in trunk.inventory.slot_count:
			if trunk.inventory.item_at(slot) != null:
				return "Empty the trunk first"
	return ""


## Buys `vehicle` from `seller_id` and puts it on display, or scraps it when
## every bay is taken.
func sell_vehicle(wallet: PlayerWallet, seller_id: int, vehicle: Node3D) -> String:
	if wallet == null:
		return "Nobody to pay"
	var problem: String = vehicle_sale_problem(seller_id, vehicle)
	if not problem.is_empty():
		return problem
	wallet.add(vehicle_sell_price(vehicle))
	VehicleOwnership.set_owner_id(vehicle, VehicleOwnership.JUNKYARD)
	var bay: int = _free_bay()
	if bay < 0:
		vehicle_sold.emit(vehicle, seller_id)
		vehicle.queue_free()
	else:
		_put_on_display(vehicle, bay)
		vehicle_sold.emit(vehicle, seller_id)
	display_changed.emit()
	return ""


# --- Display and spawning -----------------------------------------------------

## Puts a new car from the catalog into bay `index`. Returns it, or null.
func spawn_display_vehicle(index: int) -> Node3D:
	if index < 0 or index >= _bays.size() or is_instance_valid(_bays[index]):
		return null
	var offer: JunkyardVehicleOffer = catalog.pick_vehicle(_rng)
	# Prefer a model that is not on display already.
	for attempt in 6:
		if offer == null or not _on_display(offer):
			break
		offer = catalog.pick_vehicle(_rng)
	if offer == null:
		return null
	var vehicle := offer.scene.instantiate() as Node3D
	if vehicle == null:
		return null
	VehicleOwnership.set_owner_id(vehicle, VehicleOwnership.JUNKYARD)
	var pose: Transform3D = get_bay_transform(index)
	pose.origin += pose.basis.y * offer.rest_height
	vehicle.transform = pose
	_vehicle_parent().add_child(vehicle)
	vehicle.global_transform = pose
	var tank := vehicle.get_node_or_null(^"FuelTank") as VehicleFuel
	if tank != null:
		tank.fuel_liters = minf(offer.display_fuel_liters, tank.capacity_liters)
	_put_on_display(vehicle, index, false)
	return vehicle


func _put_on_display(vehicle: Node3D, index: int, move: bool = true) -> void:
	_bays[index] = vehicle
	_refill[index] = -1.0
	if move:
		_move_vehicle(vehicle, get_bay_transform(index))
	var tag := JunkyardPriceTag.new()
	tag.name = "JunkyardPriceTag"
	tag.junkyard = self
	vehicle.add_child(tag)
	display_changed.emit()


func _remove_price_tag(vehicle: Node3D) -> void:
	var tag: Node = vehicle.get_node_or_null(^"JunkyardPriceTag")
	if tag != null:
		vehicle.remove_child(tag)
		tag.queue_free()


## Moves a car to `target` at its resting height and stops it.
func _move_vehicle(vehicle: Node3D, target: Transform3D) -> void:
	var rest: float = _height_above_floor(vehicle)
	var pose := target
	pose.origin += target.basis.y * (rest + 0.05)
	vehicle.global_transform = pose
	var body := vehicle as RigidBody3D
	if body != null:
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.reset_physics_interpolation()


func _height_above_floor(vehicle: Node3D) -> float:
	var offer: JunkyardVehicleOffer = catalog.offer_for(vehicle)
	if offer != null:
		return offer.rest_height
	var floor_y: float = (global_transform * Vector3(0.0, floor_height, 0.0)).y
	return clampf(vehicle.global_position.y - floor_y, -3.0, 3.0)


func _on_display(offer: JunkyardVehicleOffer) -> bool:
	for vehicle: Node3D in _bays:
		if is_instance_valid(vehicle) and vehicle.scene_file_path == offer.scene.resource_path:
			return true
	return false


func _free_bay() -> int:
	for index in _bays.size():
		if not is_instance_valid(_bays[index]):
			return index
	return -1


func _bay_clear_of_players(index: int) -> bool:
	var spot: Vector3 = get_bay_transform(index).origin
	for node: Node in get_tree().get_nodes_in_group(VehicleInteraction.GROUP):
		var interaction := node as VehicleInteraction
		if interaction == null or not is_instance_valid(interaction.player):
			continue
		if interaction.player.global_position.distance_to(spot) < respawn_clear_distance:
			return false
		var vehicle: Node3D = interaction.get_occupied_vehicle()
		if vehicle != null and vehicle.global_position.distance_to(spot) < respawn_clear_distance:
			return false
	return true


func _vehicle_parent() -> Node:
	return get_parent() if get_parent() != null else self


func _seat_of(vehicle: Node3D) -> DriverSeat:
	for child: Node in vehicle.get_children():
		if child is DriverSeat:
			return child
	return null


func _trunk_of(vehicle: Node3D) -> VehicleTrunk:
	for child: Node in vehicle.get_children():
		if child is VehicleTrunk:
			return child
	return null


func _is_towed(vehicle: Node3D) -> bool:
	for node: Node in get_tree().get_nodes_in_group(VehicleInteraction.GROUP):
		var interaction := node as VehicleInteraction
		if interaction != null and interaction.get_towed_vehicle() == vehicle:
			return true
	return false


## Static trimesh collision for the yard floor, walls, office and pillars, built
## from the model so it always matches what is drawn. The sign text has none.
const REPLACED_MODEL_NODES: Array[String] = ["Building", "Text", "pillar_1", "pillar_2"]


func _build_collision() -> void:
	var model: Node = get_node_or_null(^"Model")
	if model == null:
		return
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = WORLD_MASK
	body.collision_mask = 0
	add_child(body)
	# The orange building and its sign are replaced by JunkyardDecor's corrugated hall.
	for old_name: String in REPLACED_MODEL_NODES:
		var old := model.find_child(old_name, true, false)
		if old != null:
			old.free()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null or mesh_instance.name == "Text":
			continue
		var shape := mesh_instance.mesh.create_trimesh_shape()
		if shape == null:
			continue
		shape.backface_collision = true
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		collider.global_transform = mesh_instance.global_transform
