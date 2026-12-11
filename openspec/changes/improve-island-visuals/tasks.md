# Tasks

## 1. Light & atmosphere

- [x] 1.1 Re-check `island.tscn`, `desert_atmosphere.gd`, `project.godot` rendering settings before editing.
- [x] 1.2 Write `resources/shaders/stylized_sky.gdshader` and `resources/environment/island_environment.tres` (gradient sky + clouds, violet-tinted sky ambient, AgX, SSAO, SDFGI, subtle glow, depth fog + aerial perspective, saturation ~1.25); verify it loads in a headless run.
- [x] 1.3 `desert_atmosphere.gd`: `use_assigned_environment` keeps the assigned environment and only places the sun; verify `main.tscn` still loads unchanged.
- [x] 1.4 `island.tscn`: assign the resource, sun ~30°, warm colour, shadow distance 300; verify headless load.
- [x] 1.5 `project.godot`: MSAA 3D 4x, directional shadow size 4096; verify `godot --headless --path . --quit` is clean.

## 2. Zones & surfaces

- [x] 2.1 `IslandZones` + zone colours in `get_vertex_color()` (heights untouched); verify headless build and that the height array is identical to before (checksum).
- [x] 2.2 Terrain shader material `.tres` with soft noise variation; load it in `island_terrain.gd` and `island_backdrop.gd`; verify headless.
- [x] 2.3 Road UVs + road shader materials (asphalt, gravel, dirt, rut); verify headless and that no collision code changed (`git diff` review).
- [x] 2.4 Toon prop template; highway and camp materials use it; verify headless.

## 3. Vegetation

- [x] 3.1 `IslandMeshes`: grass tuft, bush, pine, round tree, cactus, palm, angular rock; verify headless.
- [x] 3.2 Grass wind shader with root→tip gradient and distance shrink; verify headless.
- [x] 3.3 Scatter in 250 m cells with per-layer visibility ranges and zone species; boulder transforms/collision identical (checksum of collision faces); verify headless and load time.

## 4. Details & landmarks

- [x] 4.1 Rock arch, water tower, lighthouse with colliders, off roads/camps; verify placement checks in headless log.
- [x] 4.2 Tyre-mark/dust decals and reflector posts along roads; verify headless.
- [x] 4.3 Final grade tweaks in the environment resource.

## 6. Road bed fix

- [x] 6.1 Measure where the road ribbons sink under the terrain (worst 6.6 m on the Cove Trail, 0.1–0.5 m widely); cause: 12.5 m grid vs narrow beds, later roads re-carving earlier beds, coarse ribbons, one-way grade clamp.
- [x] 6.2 Compose road carving (strongest pull per grid point), flat bed of half width + one cell diagonal, embankment ≥ 6 m growing with the cut, two-way grade limit, pin lesser roads to better ones; verify 0 of ~900k samples under terrain.
- [x] 6.3 Dense ribbons (2.5 m) lifted over convex creases; markings laid as pitched 1 m pieces; verify headless.
- [x] 6.4 Parked cars dropped onto the ground at load; verify with a 5 s headless physics run that car, Rancher, Billiard and player rest on the ground.

## 7. Fewer guardrails

- [x] 7.1 Count guardrails before (547 segments, ~82 % continuous) and after (29 segments + 22 sloped ends) from the generator rule; verify all other collision shapes unchanged (226 identical) and removed rails have no collider.

## 8. More beautiful map

- [x] 8.1 Stylized water shader (depth gradient, shore foam, ripples) and lagoons in coast hollows, roads and camps kept dry
- [x] 8.2 Cloud shadows shared by terrain, road, grass and foliage shaders
- [x] 8.3 Per-instance colour variation for grass, bushes and trees (tree moods)
- [x] 8.4 Wind sway for trees, bushes, shrubs and cacti (foliage shader)
- [x] 8.5 Flower patches, stumps, fallen logs, gravel shoulders; collision unchanged (228 shapes)

## 5. Playtest (manual, single player)

- [ ] 5.1 Car spawns and drives the highway and a gravel road exactly as before (needs manual playtest).
- [ ] 5.2 Frame rate on the highway and in the forest is not worse than before (needs manual playtest).
- [ ] 5.3 Look check: zones, landmarks, wind, shadows, fog (needs manual playtest).
