# Proposal

## Why

Trading at a bare counter with "Press F to trade" felt lifeless. A junkyard worker behind the counter gives each yard a face.

## What Changes

- `JunkyardVendor` (node `Counter/Vendor` in `junkyard.tscn`): low-poly worker built from boxes and prisms (no external assets, no humanoid model in the project): bib overalls or an oil-stained coverall, trucker cap, full beard, work gloves, beer belly, toothpick and a rag in the back pocket. Colours, beard, cap and coverall come from the yard's seed, so the three yards differ.
- Idle animation in code: breathing, arms crossed, scratching his head. The head turns to the camera within 5 m. Animation stops beyond 60 m.
- Interaction: looking at him on foot (ray on the item query layer, walls block it, within 4 m) shows "[E] Talk"; E (`trunk_interact`) opens the existing shop and shows "What'cha need?" for 2.5 s. While he is aimed at, E talks instead of hood, refuel and trunk; Shift+E still opens the trunk. In a car E stays shift-up (the on-foot branch only runs with no seat occupied).
- `JunkyardCounter` (F to trade) is removed.

## Capabilities

### New Capabilities
- `world/junkyard-vendor`

## Impact

Shared files: `scripts/player/vehicle_interaction.gd` (aimed talker, prompt, E branch), `scenes/junkyard/junkyard.tscn`.

Tests: `tools/test_junkyard.gd` (prompt, F does nothing, E opens and closes the shop, greeting, per-yard look, head turn).
