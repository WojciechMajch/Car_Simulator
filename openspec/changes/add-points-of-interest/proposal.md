# Proposal

## Why

Large parts of the island had nothing to drive to between the camps and junkyards, and loot sat in the camps, which are meant as base sites.

## What Changes

- Seven new layout sites with a `kind` in `data/island_layout.json` (Last Chance Diner, Sundown Motel, Red Cut Quarry, Old Bonanza Mine, Relay Station, Checkpoint Bravo, Dry Creek Oil Field). Each sits next to a road, at least 600 m from camps, junkyards, landmarks and each other. The height field flattens the pad and keeps vegetation and rocks off it, as for the junkyards.
- `IslandPois` builds each site from low-poly pieces with the junkyard sheet-metal shader: buildings, walls, sandbags, containers, barrels and crates as cover, box collision, signs and one abandoned wreck. The oil field uses the `Small_Oil_Rig` and `Small_Oil_Drill` models (add_oil_rigs).
- `LootService.sites()` now uses the POIs (group `loot_sites`), gas stations, ruins and the water tower; camps are removed. New `rich_table` (`resources/loot/rich_loot.tres`, rare parts weighted higher, better condition) for POIs with `loot_tier` "rich" (checkpoint, oil field).

## Capabilities

### New Capabilities
- `world/points-of-interest`

## Impact

Shared files: `data/island_layout.json`, `island.tscn` (rich_table), `island_layout.gd` (reads `kind`), `island_world.gd` (builds the POIs).

Tests: `tools/test_loot.gd` (spots at every POI, off roads, 600 m from camps, rich table, no pickups in camps).
