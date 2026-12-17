# Proposal

## Why

Selling scrap by the handful needs stacks: with one item per slot the five slots held at most five scrap, and the junkyard shop could not offer a quantity.

## What Changes

- `ItemDefinition.max_stack` (default 1), set in every item `.tres`: Metal Scrap 20; engine parts, revolver and jerry can 1.
- `PlayerInventory` keeps a count per slot: `count_at`, `put(slot, item, count)`, `space_for`, `try_add(item, count)` (all or nothing, existing stacks first), `remove(slot, count)`, `count_of`, `move_amount` (split/merge); `move_or_swap` merges onto the same stackable item; `move_to_empty` (quick move) tops up matching stacks first.
- Hotbar and trunk panel show `xN`; in the trunk panel a right-drag moves half a stack.
- Junkyard: buying checks `space_for`; selling a slot takes one item from the stack.
- Count changes on the selected slot do not re-equip.

## Capabilities

### New Capabilities
- `player/inventory-stacking`

## Impact

Shared files: `scripts/inventory/player_inventory.gd`, `scripts/inventory/item_definition.gd`, `scripts/ui/equipment_hud.gd`, `scripts/ui/trunk_inventory_panel.gd`, all `resources/items/**/*.tres`, `scripts/world/junkyard/junkyard.gd`. Pickups (`ItemPickup`, scrap) use `try_add` unchanged and now fill stacks.

Tests: `tools/test_inventory.gd` and `tools/test_salvage.gd` expected "inventory full of scrap = full"; they now check that scrap joins its stack and that a full stack plus full slots refuses more. New `tools/test_stacking.gd`.
