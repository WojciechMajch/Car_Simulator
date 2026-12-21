class_name JunkyardCatalog
extends Resource
## Everything the junkyard trades and at what price. Item prices live on each
## ItemDefinition; this lists which items are for sale and the car prices.

@export var vehicles: Array[JunkyardVehicleOffer] = []
## Items sold at the counter. Any inventory item with a sell price can be sold.
@export var items_for_sale: Array[ItemDefinition] = []
## Used engines sold at the counter, each with random part conditions.
@export var engines_for_sale: Array[EngineDefinition] = []
## Paid for an owned car whose scene is not in `vehicles`.
@export_range(0, 1000000, 10, "or_greater", "suffix:$") var default_vehicle_sell_price: int = 400
## Asked for such a car once it is on display.
@export_range(0, 1000000, 10, "or_greater", "suffix:$") var default_vehicle_buy_price: int = 900


## The offer for a vehicle, matched by the scene it was instanced from.
func offer_for(vehicle: Node) -> JunkyardVehicleOffer:
	if vehicle == null:
		return null
	for offer: JunkyardVehicleOffer in vehicles:
		if offer != null and offer.scene != null and offer.scene.resource_path == vehicle.scene_file_path:
			return offer
	return null


func vehicle_sell_price(vehicle: Node) -> int:
	var offer: JunkyardVehicleOffer = offer_for(vehicle)
	return offer.sell_price if offer != null else default_vehicle_sell_price


func vehicle_buy_price(vehicle: Node) -> int:
	var offer: JunkyardVehicleOffer = offer_for(vehicle)
	return offer.buy_price if offer != null else default_vehicle_buy_price


func pick_vehicle(rng: RandomNumberGenerator) -> JunkyardVehicleOffer:
	var total: float = 0.0
	for offer: JunkyardVehicleOffer in vehicles:
		if offer != null and offer.scene != null:
			total += offer.spawn_weight
	if total <= 0.0:
		return null
	var roll: float = rng.randf() * total
	for offer: JunkyardVehicleOffer in vehicles:
		if offer == null or offer.scene == null:
			continue
		roll -= offer.spawn_weight
		if roll <= 0.0:
			return offer
	return vehicles.back()
