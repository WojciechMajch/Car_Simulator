# Design

## Hook

```gdscript
var modifiers: Object = null          # Drivetrain
if modifiers != null and not modifiers.can_start(): return    # toggle_engine
engine_torque *= modifiers.get_power_factor()                 # _calculate_wheel_force
burn_rate_liters_per_hour *= modifiers.get_fuel_factor()      # VehicleFuel
```
All engine starts go through `Drivetrain.toggle_engine()`. Intact parts give 1.0 / true, so driving is unchanged.

## Authority

`VehiclePartsService.remove_part(peer_id, inventory, vehicle, slot)` and `install_part(peer_id, inventory, vehicle, slot, inventory_slot)` check: car drivable by the peer (own or free), hood/service point open, engine off, matching item, slot state, inventory room (a part never joins a stack). Conditions live on the vehicle (`VehiclePartsState`) and in the item state (`{"condition": %}`).

## Slots and visuals

Slot meshes are matched by name in the engine model under `EngineMount` (`spark_plug*`, `ignition_coil*`, `fuel_injector*`, `air_filter`, `oil_filter`, `radiator`, `cable`, `piston*`). A slot without a mesh gets a box (battery) beside the radiator on the side with more room. Targets are Area3D on `ItemPickup.QUERY_LAYER`, active only while open. Missing parts hide; the aimed slot glows (ghost if missing).

## Service point

Created only when the vehicle has no `VehicleHood` child; reach 1.8 m (hood 3.5 m) so it does not take E from the fuel filler or trunk.

## Effects (part 2)

- Parts at 70 % or better count as new (factor 1.0). Below that `wear_of` rises linearly to 1 at 0 % / missing.
- Start blocked by: no or dead battery (<10 %), missing plugs, coils, cable, injectors or pistons, or the overheat lock. `start_refused(reason)` → message to the driver.
- Power: ignition (worst of plugs/coils/cable) up to −30 %, injectors −25 %, air filter −15 %, pistons −40 %, misfire −75 % for 0.1 s, heat above 112 °C up to −50 %.
- Fuel: injectors up to +50 %, air filter +25 %.
- Misfires: rolled every 6 physics ticks of running time from `hash([parts_seed, window])`, chance = ignition wear × 0.45. No global RNG: a server with the same seed and running time gets the same misfires.
- Temperature: heat from revs (more with a worn oil filter), thermostat at 90 °C, cooling scales with radiator condition (12 % without one). HUD warns from 105 °C, power drops from 112 °C, stall + no restart at 128 °C until it cools to 100 °C.
- Starting wear (`VehiclePartsWear` .tres): junkyard stock 35–100 %, 5 % missing, battery 12 %; parked cars 10–85 %, 15 % missing, battery 40 %. Rolled from the vehicle's parts seed. The starting car is intact.
- Resale: `Junkyard.vehicle_sell_price` × `value_factor()` = 0.4 … 1.0 by average condition.
