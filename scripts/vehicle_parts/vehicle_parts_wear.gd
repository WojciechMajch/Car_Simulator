class_name VehiclePartsWear
extends Resource
## How worn the parts of a group of vehicles start out (junkyard stock, cars
## left parked around the island). Rolled per vehicle from its seed.

@export_range(0.0, 100.0, 1.0, "suffix:%") var min_condition: float = 40.0
@export_range(0.0, 100.0, 1.0, "suffix:%") var max_condition: float = 100.0
## Chance that a part is missing.
@export_range(0.0, 1.0, 0.01) var missing_chance: float = 0.05
## Chance that the battery is missing (batteries walk off first).
@export_range(0.0, 1.0, 0.01) var battery_missing_chance: float = 0.1
