# Proposal

## Why

Cars should be repairable and lootable: engine parts that wear, go missing and can be swapped, with real effects on the engine, found in junkyards, wrecks and around the island.

## What Changes

Part 1 (this commit): hook, slots, install/remove.
- Drivetrain hook (approved): `Drivetrain.modifiers` (duck-typed `can_start()`, `get_power_factor()`); `VehicleFuel` multiplies burn by `get_fuel_factor()`. Null = unchanged.
- `VehiclePartsLayout` / `VehiclePartSlot` resources (`resources/vehicle_parts/default_layout.tres`, 9 slots; per-model layouts by scene path).
- `VehiclePartsService` (one per scene, the authority): attaches `VehiclePartsState` (conditions 0–100 %, missing = no entry, per-vehicle seed; the drivetrain hook) and `VehiclePartsRig` to every vehicle, also cars spawned later; the only place parts are installed/removed (peer id + inventory + vehicle).
- Rig: vehicles with a `VehicleHood` and an engine model use the hood and the engine model meshes per slot (generated battery box beside the radiator); others get a `VehicleServicePoint` at the front (E like a hood, shorter reach) and a grid of part icons. New hoods from other branches work without changes.
- `VehicleInteraction`: generic hold-F targets on the query layer (prompt, problem, seconds, finish, aimed highlight) with a progress bar; overlapping targets resolved by distance to the view ray. Engine parts panel at an open hood.
- `PlayerInventory.try_add(item, count, state)` keeps a removed part's condition.

Part 2: effects (no battery, misfire with per-vehicle seed, power/fuel, overheating + HUD warning), worn/missing parts on junkyard and parked cars, car price by part condition.
Part 3: searching wrecks, loot tables, part pickups at POIs with respawn.

## Capabilities

### New Capabilities
- `vehicle/engine-parts`

## Impact

Shared: `scripts/vehicle/drivetrain.gd` (hook, approved), `scripts/fuel/vehicle_fuel.gd`, `scripts/inventory/player_inventory.gd`, `scripts/player/vehicle_interaction.gd`, `island.tscn`, `main.tscn` (VehicleParts node), `tools/test_junkyard.gd` (car-owned colliders skipped in the footprint check). Not touched: `engine.gd`, `carscript.gd`, `vehicles/`.
