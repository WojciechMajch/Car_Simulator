# Proposal

## Why

The junkyard model (`Models/Junkyard/Junkyard.gltf`) exists but is not in the world, and the game has no economy: scrap can be picked up but is worth nothing, engine components (`Models/Engine_Components/`) cannot be obtained, and nobody owns a car. A basic money and junkyard trading loop gives scrap and cars a purpose.

## What Changes

- **Money**: a per-player wallet (balance, add, spend, affordability check) owned by `PlayerEquipment` next to the existing `PlayerInventory`; the balance is always visible in the HUD.
- **Prices**: `ItemDefinition` gets `buy_price` / `sell_price`; a `JunkyardCatalog` resource lists the cars and parts the yard trades and what it pays for a car.
- **Engine parts as items**: nine `ItemDefinition` resources for the models in `Models/Engine_Components/` (the folder the brief calls "Engine_Parts").
- **Vehicle ownership**: a small `VehicleOwnership` helper storing an owner id on each vehicle (peer id, junkyard, or nobody). Cars for sale cannot be entered; the starting car belongs to the player.
- **Junkyard**: the model is placed beside Route 9, about 280 m east of the spawn, on a flattened site from `data/island_layout.json`. The red-outlined area is the vehicle transaction zone (sell drop-off and purchase hand-over); the four bays formed by the two white lines on each side of the driveway are display/spawn bays for old cars.
- **Trading**: a counter panel (E at the office) buys parts and sells inventory items and the car parked in the transaction zone; F on a displayed car buys it, and it is moved to the transaction zone as the player's car. Sold cars are moved into a free display bay and resold.
- **Inventory icons**: the SVG icons are replaced by PNG renders of the actual 3D models (`tools/render_item_icons.gd`), lit like the first-person item view.

## Capabilities

### New Capabilities
- `economy/money`: the wallet and its HUD.
- `economy/junkyard-trading`: the site, zones, bays, prices and transactions.
- `vehicle/ownership`: who owns a vehicle and what that permits.
- `player/inventory-icons`: icons rendered from item models.

### Modified Capabilities
- None. The entry rule for cars for sale is specified in `vehicle/ownership`; `player/vehicle-entry` stays valid for every other car.

## Impact

- Shared scripts touched (coordinate with team): `scripts/player/vehicle_interaction.gd` (sale prompt, generic interactables, starting-car ownership), `scripts/player/player_equipment.gd` (wallet, money HUD, shop panel), `scripts/inventory/item_definition.gd` (prices), `scripts/world/island/island_layout.gd`, `island_heightfield.gd`, `island_world.gd` (junkyard site pad and placement), `island.tscn`, `data/island_layout.json`.
- Not touched: `carscript.gd`, `CameraFollowCar.gd`, `vehicles/`, drivetrain, engine, transmission, existing collision shapes outside the junkyard site. Vehicle physics are unchanged; display cars are ordinary vehicle scene instances.
- No networking exists yet. Transactions are methods on the junkyard node that validate everything themselves and identify players by `multiplayer.get_unique_id()`, so they can later be wrapped in server-authoritative RPCs.
