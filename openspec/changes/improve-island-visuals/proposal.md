# Proposal

## Why

The island (`island.tscn`) read as flat, evenly lit colour: the terrain was vertex colour only, the roads single-colour ribbons, and the scatter low-poly spheres drawn across the whole 8 x 5 km map with no distance culling. The team chose a **stylized indie look** (warm, saturated, readable, low-poly) instead of realism, and then settled the setting: **the island stays a desert**. Nothing on it is green; the palette is sand and ochre, terracotta, reddish rock and bleached yellow. The map should also be easy to navigate (zones, landmarks, points of interest), offer cover for gunfights, and stay open: players must be able to leave the road anywhere to reach the bases.

## What Changes

- **Look direction (BREAKING for `world/desert-atmosphere`)**: stylized, not realistic. Warm saturated palette (saturation > 1.0), soft gradient sky with clouds, warm sun, cool violet shadows instead of black, soft sand-coloured haze and fog.
- Light & atmosphere: environment in `resources/environment/island_environment.tres` with a custom gradient-and-cloud sky shader, SSAO on, SDFGI on but switchable, subtle glow, depth fog plus aerial perspective in sand colour; MSAA 3D, 4096 shadow atlas. Heat shimmer near the horizon and drifting dust/sand clouds, both switchable.
- Zones & surfaces: four desert zones (golden sand, bleached flats, terracotta badlands, pale dune sea) with soft transitions; stylized terrain shader with rock strata on steep faces and a crack pattern on dry lake pans; road shader; toon props; cloud shadows.
- Terrain: roads cut into a proper bed so they never sink under the terrain; soft sand dunes in the dune sea and parts of the west; closed hollows filled flat into salt/clay pans. Mesh and collision always come from the same heights.
- Vegetation: dry desert cover only, as MultiMesh in 250 m cells with visibility ranges: sparse clusters of dry grass, thorn bushes, saguaros, barrel cacti, prickly pears, dead trees, Joshua trees, bleached dead wood, tumbleweeds rolling in the wind.
- Landmarks & points of interest: rock arch, water tower, lighthouse, two mesas, three hoodoo clusters, an abandoned gas station on the highway and two animated oil pumpjacks.
- Roadside & props: guardrails only where needed; gravel shoulders; tyre marks, dust patches and sand drifts as decals; reflector posts; a power line along the highway; rusted car wrecks, cover rocks and oil drums with collision; skulls, bones and rotten fences without collision.

## Capabilities

### New Capabilities
- `world/island-zones`: the island's four desert zones and how they blend.
- `world/stylized-surfaces`: how terrain, roads and props are shaded; the road bed.
- `world/island-landmarks`: landmarks and points of interest.
- `world/roadside-details`: decals, markers, guardrails, power line and props along the roads and in the open.

### Modified Capabilities
- `world/desert-atmosphere`: stylized warm palette, sky, sand haze, shadows, GI/AO, environment as a resource, heat shimmer and dust.
- `world/desert-vegetation`: dry desert species, wind, colour variation, tumbleweeds, culling in cells.
- `world/desert-terrain`: dunes, dry lakes and rock strata on the island.

## Impact

- Scenes: `island.tscn` (WorldEnvironment, sun). `main.tscn` keeps its look (it does not assign the environment resource).
- Scripts: `scripts/world/desert_atmosphere.gd` and the island scripts in `scripts/world/island/`; new `island_zones.gd`, `island_meshes.gd`, `island_landmarks.gd`, `island_details.gd`, `island_materials.gd`, `island_road_index.gd`, `island_props.gd`, `island_pumpjack.gd`, `island_atmosphere.gd`.
- `project.godot`: rendering settings only; the Godot upgrade diff stays out of these commits.
- Collision: the terrain collision changes with the heights (road beds, dunes, dry lakes) because it is generated from them. Guardrails exist only where needed. New colliders: landmarks, mesas, hoodoos, cover rocks, wrecks, drums, power poles, pumpjacks and tanks. Vehicle collision and driving physics are untouched (`carscript.gd`, `CameraFollowCar.gd`, `vehicles/`, drivetrain scripts).
- No plugins, no downloads: shaders, meshes and textures are made in the project.
