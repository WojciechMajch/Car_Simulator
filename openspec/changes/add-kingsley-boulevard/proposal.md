# Proposal

## Why

The Kingsley Boulevard model is in the repository but not in the game. Kingsley has only one car so far, the Eldoro.

## What Changes

- New `vehicles/kingsley_boulevard.tscn`, built like the Eldoro and the Impaler, with its own handling (`resources/vehicles/kingsley_boulevard.tres`) and engine fits (`resources/vehicles/engine_fits/kingsley_boulevard.tres`).
- It ships with the V8 and also takes the V6 and the I6.
- Ninth parked car in the row at Route 9 (`island.tscn`).
- In the junkyard catalog for $3,200, bought back for $1,600.
- Added to the car lists of `tools/fit_engine_bays.gd`, `tools/render_engine_bays.gd` and `tools/test_engine_swap.gd`.

## Capabilities

### New Capabilities
- `vehicles/kingsley-boulevard`

## Impact

- Existing vehicles, `drivetrain.gd`, `engine.gd` and `carscript.gd` are not changed. No shared script changes.
- Ownership, loot, engine parts, wear, idle parking and item icons have no list of car models; they pick up the new car from the scene, `parked_vehicles` or the catalog.
- Tests: new `tools/test_kingsley_boulevard.gd`; `tools/test_engine_swap.gd` covers the new engine bay.
