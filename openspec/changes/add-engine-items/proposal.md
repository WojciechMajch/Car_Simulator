# Proposal

## Why

A pulled engine has to live somewhere: the inventory, a trunk or the ground, with all its parts.

## What Changes

- `EngineDefinition extends ItemDefinition`: engine type (i3, i4, i6, v6, v8), specs, model, cylinders, diesel, sound scenes. State `{"parts": {slot: condition}, "specs": path}`; missing parts have no entry. `condition()` averages parts, missing ones count as 0.
- Items `resources/items/engines/engine_*.tres` with icons rendered from the real model by `tools/render_item_icons.gd`. New specs `inline_3.tres`, `inline_4.tres`, `v8.tres`.
- `ItemDefinition` hooks, defaults unchanged: `carry_speed_factor` (engines 0.6), `price_factor(state)`, `loot_state(condition, rng)`.
- Engines do not stack (max_stack 1) and fit in a trunk like any item. `PlayerEquipment` sets `PlayerController.carry_speed_factor` to the lowest factor in the inventory.
- `VehiclePartsState.expand_layout` is shared by the car and the item, so slot ids match.

## Capabilities

### New Capabilities
- `inventory/engine-items`

## Impact

`item_definition.gd`, `player_controller.gd`, `player_equipment.gd`, `vehicle_parts_state.gd`. Tests: `tools/test_engine_swap.gd`.
