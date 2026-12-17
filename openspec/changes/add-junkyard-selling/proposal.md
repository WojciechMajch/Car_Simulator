# Proposal

## Why

With stacks the player brings 20+ scrap at once. Selling one at a time is tedious, and a sale should show what it pays before it happens.

## What Changes

- `Junkyard` (the single authority for trades): `sell_item(..., slot, amount)`, `sell_items(wallet, inventory, item, amount)` (all or nothing, smallest stacks first), `sell_quote`, `scrap_in`, `scrap_quote`, `sell_all_scrap`. Scrap is priced with the yard's scrap multiplier.
- Shop panel, sell column: one row per kind of item with the held total, an amount box (1..held) and "$X each · $total"; a "Sell all scrap (N for $T)" button on top. Every sale first shows "Sell N × Item at $X each = $T?" with Confirm / Cancel; nothing changes before Confirm. Closing the panel drops a waiting sale.
- Tests at all three yards.

## Capabilities

### New Capabilities
- `economy/junkyard-selling`

## Impact

`scripts/world/junkyard/junkyard.gd`, `scripts/ui/junkyard_shop_panel.gd`, `tools/test_junkyard.gd`. Builds on `add-inventory-stacking`.
