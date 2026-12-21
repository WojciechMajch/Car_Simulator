# Proposal

## Why

Players should be able to pull an engine and fit another one, keeping all parts.

## What Changes

- `VehicleEngineTarget` (hold F, `engine_swap_seconds` = 8 s, progress bar of `VehicleInteraction`) over the engine or the empty bay; part targets inside it win when aimed at.
- `VehiclePartsService.remove_engine` / `install_engine`: owner, hood open, engine off, car standing (< 0.5 m/s), engine type allowed by the car's `VehicleEngineFit`, room in the inventory. Everything goes through the service (one authority, peer ids, multiplayer-ready).
- Pulling: the state hands out all part conditions (`VehiclePartsState.remove_engine`), the model goes, the car has "No engine" and will not start.
- Fitting: model at the transform for its type, `engine_specs` set and `apply_engine_specs()` called, engine sound nodes swapped, part slots and conditions from the item. An engine pulled from a car keeps that car's specs.
- `VehiclePartsRig.build_slots` rebuilds targets and labels for the new engine.

## Capabilities

### New Capabilities
- `vehicles/engine-swap`

## Impact

`vehicle_engine_mount.gd`, `vehicle_parts_service.gd`, `vehicle_parts_state.gd`, `vehicle_parts_rig.gd`, `vehicle_interaction.gd` (aim priority only). No change to `carscript.gd`, `drivetrain.gd` or `engine.gd`.
