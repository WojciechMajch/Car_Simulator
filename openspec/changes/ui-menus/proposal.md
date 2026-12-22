# Proposal

## Why

Trunk, shop, parts list and construction menu each had their own look, and Esc quit the game while the trunk was open.

## What Changes

- Trunk, shop, engine parts and construction menus use the shared theme: same headers, slots, condition bars and close row.
- Tooltips with name, condition and price.
- Trunk: the dragged item follows the cursor and the target slot lights up. Esc closes it.
- Shop: tabs "Buy" and "Sell" with item cards. The amount to sell is set with a slider in the confirmation dialog instead of a number field per row.
- Menus fade in and out. They expose `is_open`.

## Capabilities

### New Capabilities
- `ui/menus`

## Impact

`scripts/ui/`, `construction_panel.gd`, open checks in `player_equipment.gd` and `construction.gd`, tests that click slots or read the menus. No game logic.
