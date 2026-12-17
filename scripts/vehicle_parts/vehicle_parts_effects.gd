class_name VehiclePartsEffects
extends Resource
## What worn and missing engine parts do. All factors multiply engine torque
## (power) or fuel burn; 1.0 = no effect. Tuned in
## resources/vehicle_parts/missing_effects.tres.

@export_group("Worn parts")
## At or above this condition a part works like new.
@export_range(0.0, 100.0, 1.0, "suffix:%") var good_condition: float = 70.0
## Below this the battery cannot turn the engine over.
@export_range(0.0, 100.0, 1.0, "suffix:%") var dead_battery: float = 10.0
## Power lost at 0 % for the worst ignition part (plugs, coil, cable).
@export_range(0.0, 1.0, 0.01) var worn_ignition_power_loss: float = 0.3
@export_range(0.0, 1.0, 0.01) var worn_injector_power_loss: float = 0.25
@export_range(0.0, 1.0, 0.01) var worn_air_filter_power_loss: float = 0.15
@export_range(0.0, 1.0, 0.01) var worn_piston_power_loss: float = 0.4
@export_range(0.0, 2.0, 0.01) var worn_injector_extra_fuel: float = 0.5
@export_range(0.0, 2.0, 0.01) var worn_air_filter_extra_fuel: float = 0.25
## Misfire chance per 0.1 s at 0 % ignition.
@export_range(0.0, 1.0, 0.01) var worn_ignition_misfire_chance: float = 0.45
## Extra heat at 0 % oil filter.
@export_range(0.0, 2.0, 0.01) var worn_oil_filter_extra_heat: float = 0.4

@export_group("Missing parts")
## Each missing spark plug costs this share of one cylinder's power
## (1.0: a 4-cylinder loses 25 % per plug).
@export_range(0.0, 2.0, 0.01) var missing_plug_cylinder_share: float = 1.0
## Misfire chance per 0.1 s with any plug missing.
@export_range(0.0, 1.0, 0.01) var missing_plug_misfire_chance: float = 0.5
## Power with pistons missing (at most).
@export_range(0.0, 1.0, 0.01) var missing_piston_power: float = 0.3
@export_range(0.0, 1.0, 0.01) var missing_piston_misfire_chance: float = 0.6
## Seconds a engine with a missing piston runs before it dies.
@export_range(0.5, 120.0, 0.5, "suffix:s") var missing_piston_stall_seconds: float = 6.0
@export_range(0.0, 1.0, 0.01) var missing_air_filter_power: float = 0.8
@export_range(1.0, 3.0, 0.01) var missing_air_filter_fuel: float = 1.3
## Heat multiplier without an oil filter.
@export_range(1.0, 5.0, 0.05) var missing_oil_filter_heat: float = 2.0
## Cooling left without a radiator (1.0 = a new radiator).
@export_range(0.0, 1.0, 0.01) var missing_radiator_cooling: float = 0.0

@export_group("Misfire and heat")
## Power during a misfire.
@export_range(0.0, 1.0, 0.01) var misfire_power: float = 0.25
## °C per second at idle (scaled up to 1.0 + idle share at redline).
@export_range(0.1, 20.0, 0.1) var heat_rate: float = 3.0
## Cooling a dead (0 %) but fitted radiator still gives.
@export_range(0.0, 1.0, 0.01) var dead_radiator_cooling: float = 0.12
