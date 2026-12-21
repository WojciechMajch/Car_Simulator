# Proposal

## Why

Engines need a source and a market.

## What Changes

- `JunkyardCatalog.engines_for_sale`; each junkyard keeps one used engine per type with random parts (`EngineDefinition.used_state`), restocked after a sale.
- Price = item price × `price_factor` (30 % for a dead engine up to 100 %). Sell price is 45 % of the buy price at most, below any yard's cheapest buy price, so buying and selling never makes money. The V8 costs the most.
- Selling uses the state of the sold item (`Junkyard.slot_sell_price`); the shop lists engines one per row with their condition.
- Inventory full: the engine is put down as a `PartPickup` in the red zone beside the handover spot.
- `rich_loot.tres` (military checkpoint, oil field): rare engine finds with random parts. `LootTable` asks the item for its loot state.

## Capabilities

### New Capabilities
- `economy/engine-trading`

## Impact

`junkyard.gd`, `junkyard_catalog.gd`, `junkyard_shop_panel.gd`, `loot_table.gd`, `junkyard_catalog.tres`, `rich_loot.tres`. Tests: `tools/test_engine_swap.gd`.
