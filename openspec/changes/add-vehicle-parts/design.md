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
