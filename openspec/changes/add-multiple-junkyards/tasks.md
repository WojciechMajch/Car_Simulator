# Tasks

## 1. Inspection
- [x] 1.1 Audit `junkyard.gd`, price tag, counter, shop panel, `island_world.gd` for single-yard assumptions.

## 2. Instances and pricing
- [x] 2.1 `site_name`, `display_name`, `pricing` on `Junkyard`; per-yard price methods; panel uses them.
- [x] 2.2 `JunkyardPricing` + three `.tres`; `ItemDefinition.is_scrap`.
- [x] 2.3 `IslandWorld.junkyards`; floor levelled inside the walls only.

## 3. Map
- [x] 3.1 Probe sites; three sites in `island_layout.json`; mask margin.
- [x] 3.2 Three yard instances in `island.tscn`; landmark sign.

## 4. Verification
- [x] 4.1 `tools/test_junkyard.gd`: distances, road access, gate step, clear driveway, clean footprint (mask + collision + real MultiMesh data with a renderer), per-yard prices, scrap sale at each yard, independent zones/bays/timers.
- [x] 4.2 Existing tests green; screenshots from far and near.
