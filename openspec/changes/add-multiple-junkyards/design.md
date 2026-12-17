# Design

## Instance audit

`Junkyard` had no statics or autoloads. Per-yard state: `_bays`, `_bay_markers`, `_refill`, `_rng`, `transaction_zone`, `HandoverSpot`, `Counter`, price tags (each holds its yard). Shared on purpose: `PlayerWallet` (per player), `VehicleOwnership` metadata (`JUNKYARD` = -1 for all yards; a car is only tradable by the yard whose bay holds it, `buy_vehicle` checks `_bays.find`), `JunkyardCatalog`. The only single-yard assumption was `IslandWorld.junkyard`; it is now `junkyards: Array[Junkyard]`.

## Site selection

Probe over every road (every 6th centre-line point, both sides), centre `road + normal * (31.7 + half width + min(blend, 30) + 3)`, rotation so the gate (+X) faces the road. Rejected when any footprint point is on/near a road (< 6 m), near the basin edge (< 120 m), in a camp or dry lake, or near the spawn (900 m), landmarks (260 m), camps (radius + 150 m) or the highway ruins. Ranked by height range. Two picks were then moved 12 m away from the road so the road's blend does not reach the gate-side wall corner.

| Yard | Road | Centre | Rotation | Pricing |
| --- | --- | --- | --- | --- |
| Dry Wash Salvage | Southwest Spur | (-2330, 879.4) | -177° | scrap ×1.4, items ×1.1 |
| Route 9 Auto Wreckers | Route 9 | (-584, 119) | 91° | cars ×1.1 buy and sell |
| Ridge Pass Junk | Northeast Pass | (1521.3, -1891.1) | 96° | cars ×0.8, parts ×0.9, scrap ×0.85 |

## Prices

`Junkyard.item_buy_price`, `item_sell_price` (scrap multiplier when `is_scrap`), `vehicle_price`, `vehicle_sell_price` apply `JunkyardPricing.apply(base, multiplier)` (rounded). Trades and the counter panel use only these.

## Landmark

`Landmark` (StaticBody3D) outside the gate-side wall at model (37, 0.15, 38): 32 m pole with collision, 24 × 7 m board facing the road, "JUNKYARD" both sides and the yard name on the road side. No visibility range, so it shows at any distance the camera draws.
