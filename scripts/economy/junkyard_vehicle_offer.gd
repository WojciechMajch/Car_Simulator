class_name JunkyardVehicleOffer
extends Resource
## One car model the junkyard trades.

## The vehicle scene from `vehicles/`, instanced unchanged.
@export var scene: PackedScene
## What a player pays for this car in a display bay.
@export_range(0, 1000000, 10, "or_greater", "suffix:$") var buy_price: int = 1000
## What the junkyard pays a player for this car.
@export_range(0, 1000000, 10, "or_greater", "suffix:$") var sell_price: int = 500
## Fuel in the tank of a car the junkyard puts on display, in litres.
@export_range(0.0, 70.0, 0.5, "suffix:L") var display_fuel_liters: float = 8.0
## How often this car is picked to refill an empty bay, relative to the others.
@export_range(0.0, 10.0, 0.1) var spawn_weight: float = 1.0
## Height of the car's origin above flat ground once it has settled on its
## suspension, in m. Used to place it in a bay or the handover spot.
@export_range(-3.0, 3.0, 0.01, "suffix:m") var rest_height: float = 0.0
