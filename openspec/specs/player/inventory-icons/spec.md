# player/inventory-icons Specification

## Purpose
Added by the junkyard trading change (2026-12-16).

## Requirements

### Requirement: Item icons show the item's 3D model

Every item icon SHALL be a render of the model the game shows for that item (its first-person view scene, its glTF model, or its procedural mesh), on a transparent background, framed to fill the slot and lit like the first-person item view.

#### Scenario: Inventory with parts
- **WHEN** the inventory holds a spark plug, a battery and metal scrap
- **THEN** each slot shows a picture of that model, recognisable at slot size

### Requirement: Icons can be regenerated

The icons SHALL be produced by `tools/render_item_icons.gd`, which renders every item listed in it to `resources/items/icons/`.

#### Scenario: Adding a model
- **WHEN** a new item and its source are added to the tool's list and the tool is run
- **THEN** a matching icon PNG is written
