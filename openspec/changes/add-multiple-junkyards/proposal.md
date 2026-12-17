# Proposal

## Why

There was one junkyard, 280 m from the spawn. Three yards spread over the island give players a reason to travel, and per-yard prices let them shop around.

## What Changes

- `Junkyard` is fully per instance: bays, red zone, counter, restock timers and price tags belong to one yard. Wallet, vehicle ownership and the catalog stay shared. New exports: `site_name`, `display_name`, `pricing`.
- `IslandWorld.junkyards` (array) replaces the single `junkyard`; each yard is placed on the layout site named by its `site_name`.
- `data/island_layout.json` `sites`: three yards replace the old one — *Dry Wash Salvage* (southwest, Southwest Spur), *Route 9 Auto Wreckers* (centre, Route 9), *Ridge Pass Junk* (northeast, Northeast Pass). Each pad is flattened like before; the camp mask now covers half a cell more so no scatter lands at the corners.
- The yard floor is levelled to the ground inside the walls only (road blending may lift ground under a wall corner, which the wall hides).
- `JunkyardPricing` resource (`resources/economy/pricing/*.tres`) with buy/sell/scrap/vehicle multipliers and a tagline shown at the counter. `ItemDefinition.is_scrap` marks scrap.
- Each yard has a 32 m landmark pole with a "JUNKYARD" board and its name, visible from far away.

## Capabilities

### New Capabilities
- `economy/junkyard-pricing`: per-yard price multipliers.

### Modified Capabilities
- `economy/junkyard-trading`: several yards instead of one; placement rules; landmark.

## Impact

- Shared scripts: `scripts/world/island/island_world.gd` (array export), `island_heightfield.gd` (mask margin), `scripts/inventory/item_definition.gd` (`is_scrap`), `island.tscn`.
- Junkyard code: `junkyard.gd`, `junkyard_shop_panel.gd`, `scenes/junkyard/junkyard.tscn`.
- The old site beside the spawn is gone. Terrain changes only around the three pads; scatter outside them may shift slightly because the masked area moved.
- Not touched: vehicles, engine, drivetrain, carscript.
