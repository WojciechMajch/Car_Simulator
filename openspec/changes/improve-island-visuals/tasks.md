# Tasks

## 1. Light & atmosphere

- [x] 1.1 Re-check `island.tscn`, `desert_atmosphere.gd`, `project.godot` rendering settings before editing.
- [x] 1.2 Write `resources/shaders/stylized_sky.gdshader` and `resources/environment/island_environment.tres`; verify it loads in a headless run.
- [x] 1.3 `desert_atmosphere.gd`: `use_assigned_environment` keeps the assigned environment and only places the sun; verify `main.tscn` still loads unchanged.
- [x] 1.4 `island.tscn`: assign the resource, sun ~30°, warm colour, shadow distance 300; verify headless load.
- [x] 1.5 `project.godot`: MSAA 3D, directional shadow size 4096; verify `--headless --quit` is clean.

## 2. Zones & surfaces

- [x] 2.1 `IslandZones` + zone colours in `get_vertex_color()`; verify headless build.
- [x] 2.2 Terrain shader material `.tres`; load it in `island_terrain.gd` and `island_backdrop.gd`; verify headless.
- [x] 2.3 Road UVs + road shader materials (asphalt, gravel, dirt, rut); verify headless.
- [x] 2.4 Toon prop template; highway and camp materials use it; verify headless.

## 3. Vegetation (first pass)

- [x] 3.1 `IslandMeshes` low-poly meshes; verify headless.
- [x] 3.2 Grass wind shader with root→tip gradient and distance shrink; verify headless.
- [x] 3.3 Scatter in 250 m cells with per-layer visibility ranges; boulder transforms/collision identical; verify headless and load time.

## 4. Details & landmarks

- [x] 4.1 Rock arch, water tower, lighthouse with colliders, off roads/camps.
- [x] 4.2 Tyre-mark/dust decals and reflector posts along roads.
- [x] 4.3 Final grade tweaks in the environment resource.

## 6. Road bed fix

- [x] 6.1 Measure where the road ribbons sink under the terrain and find the cause.
- [x] 6.2 Compose road carving, flat bed, embankment ≥ 6 m, two-way grade limit, pin lesser roads; verify 0 of ~900k samples under terrain.
- [x] 6.3 Dense ribbons lifted over convex creases; markings as pitched 1 m pieces.
- [x] 6.4 Parked cars dropped onto the ground at load; verify with a 5 s headless physics run.

## 7. Fewer guardrails

- [x] 7.1 Guardrails from the generator rule only (547 → 29 segments + 22 sloped ends); removed rails have no collider.

## 8. More beautiful map

- [x] 8.1 Stylized water and lagoons (superseded by 10.3: replaced by dry lakes)
- [x] 8.2 Cloud shadows shared by terrain, road, grass and foliage shaders
- [x] 8.3 Per-instance colour variation in the MultiMeshes
- [x] 8.4 Wind sway for trees and bushes (foliage shader)
- [x] 8.5 Stumps, fallen logs, gravel shoulders (flower patches superseded by 9.1)

## 9. Desert vegetation

- [x] 9.1 Replace green plants with dry grass clusters (~98k tufts instead of ~490k), thorn bushes, saguaros, barrel cacti, prickly pears, dead trees, Joshua trees; nothing green.
- [x] 9.2 Grass tyre-surface query mesh built from the dry-grass cluster centres; verify roads read asphalt/dirt and never grass.
- [x] 9.3 Tumbleweeds rolling in the wind on checked level stretches, visual only.

## 10. Terrain & rock

- [x] 10.1 Desert palette for all zones; dunes in the dune sea and western desert, built into the height field before the roads.
- [x] 10.2 Rock strata and dry-lake cracks in the terrain shader.
- [x] 10.3 Dry lakes from closed hollows (roads and camps kept ≥ 0.8 m above); lagoons and the water shader removed.
- [x] 10.4 Mesas and hoodoo clusters with collision, on the basin floor only.
- [x] 10.5 Cover rocks with collision along roads, around camps and at landmarks; lesser roads stop at the asphalt edge; verify 0 of ~857k ribbon samples under terrain, spawn unchanged.

## 11. Props & points of interest

- [x] 11.1 Power line along the highway (poles with collision, sagging wires).
- [x] 11.2 Rusted wrecks with collision; drums with collision; skulls, bones, fences without.
- [x] 11.3 Abandoned gas station on the highway; two animated pumpjacks with tanks.
- [x] 11.4 Sand drift decals on road edges; verify no instance of any layer stands on a road.

## 12. Atmosphere

- [x] 12.1 Sand-coloured fog, horizon band and backdrop haze; warmer ambient.
- [x] 12.2 Switchable heat shimmer near the horizon; verify it changes only the horizon band.
- [x] 12.3 Switchable dust motes and sand clouds following the camera.

## 5. Playtest (manual, single player)

- [ ] 5.1 Car spawns and drives the highway, a gravel road, dunes and a salt pan as expected (needs manual playtest).
- [ ] 5.2 Frame rate on the highway and near the props is not worse than before (needs manual playtest).
- [ ] 5.3 Look check: zones, landmarks, wind, tumbleweeds, pumpjacks, heat shimmer, dust, fog (needs manual playtest).
