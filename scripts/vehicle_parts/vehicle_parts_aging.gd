class_name VehiclePartsAging
extends Resource
## How fast fitted parts wear out while the engine runs. Tuned in
## resources/vehicle_parts/aging.tres.

## Running hours at full revs for a part to go from 100 % to 0 %, per layout
## slot id (per-cylinder parts use their group). Missing groups never wear.
@export var hours_to_zero: Dictionary = {
	&"air_filter": 3.0, &"oil_filter": 3.0, &"spark_plugs": 3.5, &"fuel_injectors": 4.0,
	&"ignition_coils": 4.0, &"ignition_cable": 4.5, &"battery": 4.5, &"radiator": 4.5, &"pistons": 5.0,
}
## Wear at idle as a share of wear at full revs.
@export_range(0.0, 1.0, 0.01) var idle_share: float = 0.05
## Wear multiplier while overheated (above VehiclePartsState.OVERHEAT_TEMP),
## per group; others use default_heat_factor.
@export var heat_factors: Dictionary = {&"pistons": 4.0, &"radiator": 4.0}
@export_range(1.0, 10.0, 0.1) var default_heat_factor: float = 1.5
## Wear is booked this often, not every frame.
@export_range(0.1, 60.0, 0.1, "suffix:s") var tick_seconds: float = 5.0
