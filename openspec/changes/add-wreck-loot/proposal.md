# Proposal

## Why

Worn and missing engine parts (add-vehicle-parts) need a way to find replacements in the world besides the junkyard shop.

## What Changes

- `LootTable` / `LootEntry` resources: optional scrap, weighted rolls for parts with a condition range. `resources/loot/wreck_loot.tres` (scrap + 2 rolls at 45 %), `resources/loot/poi_loot.tres` (one part). Weights: spark plug 10, filters 8, cable 6, coil 4, battery 3, radiator 2, injector 2, piston 1.
- `LootService` (node "Loot" in island.tscn), the one authority: wreck search state (searched until when, search counts) and pickup spots. Calls take a peer id. Finds are seeded per wreck and search.
- A `WreckSearchTarget` per `AbandonedWreck` (kept under the Loot node, the wrecks stay unchanged): hold F with progress bar through the existing hold-target mechanism in VehicleInteraction; "Already searched" until `wreck_respawn_seconds`. All finds fit into the inventory or none are taken ("Inventory full").
- `PartPickup` (an `ItemPickup`) carries the part's condition; shows the part's model. Placed per seed around camps, salvage landmarks (gas stations, ruins) and the water tower; never on roads or within `junkyard_clearance` of a junkyard; respawn on the same spot after `poi_respawn_seconds` with no player near.

## Capabilities

### New Capabilities
- `world/wreck-loot`

## Impact

Shared files: `island.tscn` (new Loot node). No changes to VehicleInteraction, ItemPickup, the wrecks or the scrap spawner.

Tests: new `tools/test_loot.gd`.
