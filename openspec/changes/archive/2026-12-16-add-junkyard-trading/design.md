# Design

## Existing systems reused

- `PlayerInventory` (`scripts/inventory/player_inventory.gd`): bought parts go in with `try_add`, sold items leave with `put(slot, null)`. No second inventory.
- `ItemDefinition` resources (`resources/items/*.tres`): prices are new exports on the same class; icons stay in `icon`.
- `PlayerEquipment` (`scripts/player/player_equipment.gd`): owns the inventory and the HUD canvas layer, so it also owns the wallet, the money label and the shop panel. Panel opening reuses the trunk panel pattern (controls locked, mouse visible).
- `VehicleInteraction`: still the only node that knows player and vehicle. It skips seats of cars for sale, and offers generic `world_interactables` (junkyard counter, cars for sale).
- `IslandHeightfield._apply_pad` / `_mark`: the junkyard site is flattened exactly like a camp and marked in the camp mask, so scatter, wrecks and props keep clear of it. The highway is carved afterwards, so it is never changed by the pad.
- Vehicle scenes in `vehicles/` are instanced unchanged for display cars.

## New pieces

| File | Role |
| --- | --- |
| `scripts/economy/player_wallet.gd` | `PlayerWallet` (RefCounted): `balance`, `changed`, `add`, `can_afford`, `try_spend`. |
| `scripts/economy/vehicle_ownership.gd` | Static helpers; owner id in vehicle metadata `owner_id` (`0` nobody, `-1` junkyard, `>0` peer id). |
| `scripts/economy/junkyard_catalog.gd` + `resources/economy/junkyard_catalog.tres` | Car offers (scene, buy/sell price, display fuel), parts for sale, default car price. |
| `scripts/economy/junkyard_vehicle_offer.gd` | One car entry. |
| `scripts/world/junkyard/junkyard.gd` + `scenes/junkyard/junkyard.tscn` | Model, collision, zones (`TransactionZone`, `Bay1..4`), counter, transactions, display/spawn system. |
| `scripts/world/junkyard/junkyard_counter.gd` | Interactable that opens the shop. |
| `scripts/world/junkyard/junkyard_price_tag.gd` | Interactable price tag on display cars. |
| `scripts/ui/junkyard_shop_panel.gd` | Buy parts, sell items, sell car. |
| `scripts/ui/money_hud.gd` | Balance label. |
| `tools/render_item_icons.gd` | Renders item icons to `resources/items/icons/`. |

## Junkyard layout (model space)

Measured from the ground texture UVs and a top-down render: floor top at `y = 0.15`, walls at `x = ±31.7`, `z = ±44`, gate in the `+X` wall for `|z| < 9.06`.

- Red outline (transaction zone): `x ∈ [-10.9, -0.5]`, `z ∈ [-31.8, -9.2]`, bounded by the office on the west.
- White lines at `x ≈ 13.6` and `x ≈ 23.2`, north (`z < -9`) and south (`z > 9`) of the driveway. The four bays are the lanes `x ∈ [14.2, 22.7]` and `[23.8, 31.7]` on each side; cars stand in them facing the driveway.
- Counter at the office front, beside the transaction zone.

## Transactions

All go through `Junkyard` and return a result string; each validates first and changes state only on success:

- `buy_item(buyer, item)`: needs room in inventory and funds; spend, then `try_add` (refund if adding fails).
- `sell_item(seller, slot)`: item must have `sell_price > 0`; clear slot, add money.
- `buy_vehicle(buyer, vehicle)`: vehicle must be for sale and the transaction zone clear; spend, set owner, move the car to the zone, free its bay, schedule a respawn.
- `sell_vehicle(seller)`: the car in the transaction zone must belong to the seller, be empty, stationary, not towed and its trunk empty; add money, set owner to junkyard, move to a free bay (or scrap it when none is free).

## Multiplayer notes

Owner ids are peer ids; the wallet lives on each player's equipment. The transaction methods are the single place state changes, so a network layer only needs to run them on the authority and replicate wallet balance, inventory slots and vehicle owner/transform. Not verified with multiple clients.
