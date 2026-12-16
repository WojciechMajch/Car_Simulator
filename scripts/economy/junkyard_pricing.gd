class_name JunkyardPricing
extends Resource
## Per-junkyard price multipliers on top of the shared catalog and item prices.
## A junkyard without one trades at catalog prices.

## Applied to what the junkyard charges for parts and items.
@export_range(0.1, 5.0, 0.05) var item_buy_multiplier: float = 1.0
## Applied to what the junkyard pays for items that are not scrap.
@export_range(0.1, 5.0, 0.05) var item_sell_multiplier: float = 1.0
## Applied to what the junkyard pays for scrap (items with `is_scrap`).
@export_range(0.1, 5.0, 0.05) var scrap_sell_multiplier: float = 1.0
## Applied to the price of cars on display.
@export_range(0.1, 5.0, 0.05) var vehicle_buy_multiplier: float = 1.0
## Applied to what the junkyard pays for a player's car.
@export_range(0.1, 5.0, 0.05) var vehicle_sell_multiplier: float = 1.0
## One line shown at the counter, e.g. "Pays extra for scrap".
@export var tagline: String = ""


static func apply(price: int, multiplier: float) -> int:
	return maxi(0, roundi(float(price) * multiplier)) if price > 0 else 0
