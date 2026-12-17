# Proposal

## Why

Smoke for every worn part was too noisy, the battery was a generated box next to an engine model that already has a battery, and parts never wore out.

## What Changes

- Steam only: `VehiclePartsState.steam` (0..1) follows the temperature, from 85 % of the critical temperature to dense at it; rises over `rise_seconds`, fades over `fade_seconds` (lingers while a stopped engine cools). Oil smoke, exhaust soot and the throttle read from the drivetrain are removed. `smoke.tres` holds only steam values.
- Battery slot uses the engine models' battery mesh (`Cube.001`, imported as `Cube_001`, in Inline_4 and Inline_6). The generated box stays as fallback when a model has no matching mesh; no current model needs it.
- Wear over time: `VehiclePartsAging` (`aging.tres`) sets hours at full revs from 100 % to 0 % per part (filters 3 h … pistons 5 h), idle share, overheat factors (pistons, radiator ×4; others ×1.5) and the booking interval (5 s). Booked in `VehiclePartsState.simulate`, only while running.

## Impact

Supersedes the smoke requirement of `add-vehicle-parts`. Files: `scripts/vehicle_parts/*` (state, smoke, smoke settings, aging, slot doc, rig doc), `resources/vehicle_parts/{smoke,aging,default_layout}.tres`, `tools/test_vehicle_parts.gd`. No changes to drivetrain.gd, engine.gd, carscript.gd or vehicles/.
