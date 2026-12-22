# Proposal

## Why

The new desert map had better terrain and passes, but lost the old asphalt look, three quarters of its roads, all camps and all but one junkyard. Its points of interest were sparse and several could not be reached by car.

## What Changes

- The new terrain, highway loop and passes stay. 17 secondary roads connect them.
- The old asphalt look returns on the new roads: centre and edge lines, dashes, cracks, gravel shoulders, the sealed tunnel and the broken road end.
- Four junkyards: Route 9, Dry Wash, Ridge Pass and the new Dune Sea Breakers, each with its own palette and prices.
- The eight camps return on flat ground beside roads, without a base plate.
- Junkyards, camps and points of interest share one sign design: coloured frame, light board, fitted lettering.
- The gas station and patrol shed ruins return. New: airstrip, truck stop, solar farm, drive-in, mission. Every site gets cover, lamps and wrecks.
- 66 wrecks, none on a road. The old plant and rock counts, mostly near roads and sites, and the cover rocks.
- Empty parked vehicles far from players stop simulating.

## Impact

- `data/island_layout.json`, `island.tscn`, `scripts/world/island/*`, `scripts/world/junkyard/*`, new `scripts/world/idle_vehicles.gd`.
- Tests: `test_map.gd` is new; `test_junkyard`, `test_salvage`, `test_loot`, `test_vehicle_parts` and `verify_island_layout.js` are updated.
- Not touched: drivetrain, engine, carscript, `vehicles/`, UI and main menu.
