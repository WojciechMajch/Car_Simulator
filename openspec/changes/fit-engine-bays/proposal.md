# Proposal

## Why

The engine models sat at hand-picked spots: some poked through the hood (Impaler), some were off-centre or too small (Billiard). Before engines can be swapped, every engine type a car takes needs a checked place in its bay.

## What Changes

- `VehicleEngineBay` marker (box) under `car_model` of every hooded car: from the firewall to the grille, between the front wheels, from the front axle up to the underside of the closed hood.
- `VehicleEngineFit` resource per car (`resources/vehicles/engine_fits/<car>.tres`): the engine types that fit and the model transform for each.
- `tools/fit_engine_bays.gd` measures the bays (hood underside by raycasts against the hood triangles) and writes the fits: one scale per car (so an I3 looks smaller than an I6), engine back 1.5 cm in front of the firewall (the hood's rear edge), standing on the bay floor at front-axle height (frame and mounts), the engine block (crankshaft) on the car's centre line between the front wheels.
- Vehicle scenes: only the `EngineMount` (transform reset, `engine_item`, `fit`, new `engine_model_transform`) and the new `EngineBay` marker change. Driving physics untouched.
- `tools/render_engine_bays.gd`: hood-open screenshots (front-top and side) of every car and engine type to `docs/engine_swap/`.
- Sedan: no hood and no engine mount, unchanged.

## Capabilities

### New Capabilities
- `vehicles/engine-bays`

## Impact

Changed `vehicles/*.tscn` for Billiard, Passant, Homestead, Eldoro, Impaler, Outrider, Contender and Rancher (engine mount and bay marker only). Tests: `tools/test_engine_swap.gd` (bounds, hood clearance).
