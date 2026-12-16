# Tasks

## 1. Inspection
- [x] 1.1 Inspect inventory, equipment HUD, trunk panel, vehicle interaction, island world/heightfield, vehicle scenes and the junkyard model.

## 2. Money and prices
- [x] 2.1 `PlayerWallet` on `PlayerEquipment`, money HUD.
- [x] 2.2 Prices on `ItemDefinition`; engine-part item resources; catalog resource.

## 3. Ownership and junkyard
- [x] 3.1 `VehicleOwnership`; starting car owned by the player; seats of cars for sale not offered.
- [x] 3.2 Junkyard site in layout + heightfield pad; scene with collision, zones, bays, counter; placed by `IslandWorld`.
- [x] 3.3 Display/spawn system, buying and selling cars, shop panel for parts and items.

## 4. Icons
- [x] 4.1 `tools/render_item_icons.gd`; render all item icons; switch resources to PNGs.

## 5. Verification
- [x] 5.1 Headless test `tools/test_junkyard.gd`: buy, sell, insufficient funds, full inventory, vehicle transfer both ways, scrap sale.
- [x] 5.2 Existing `tools/test_inventory.gd` and `tools/test_salvage.gd` still pass; island loads; screenshot of junkyard and HUD icons.
