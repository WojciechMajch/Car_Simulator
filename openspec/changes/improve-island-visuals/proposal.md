# Proposal

## Why

The island (`island.tscn`) reads as flat, evenly lit colour: the terrain is vertex colour only, the roads are single-colour ribbons, and the scatter is low-poly spheres drawn across the whole 8 x 5 km map with no distance culling. The team has chosen a **stylized indie look** (warm, saturated, readable, low-poly, in the spirit of small driving/exploration indies) instead of realism. The map should also be easier to navigate: distinct zones and a few landmarks.

## What Changes

- **Look direction (BREAKING for `world/desert-atmosphere`)**: stylized, not realistic. Warm saturated palette (saturation > 1.0), soft gradient sky with light clouds, warm sun, blue/violet shadows instead of black, soft sky-coloured distance fog for depth. Replaces the "dusty, saturation below 1.0, ACES" requirement.
- Phase 1 – Light & atmosphere: environment in `resources/environment/island_environment.tres` with a custom gradient-and-cloud sky shader, sky ambient tinted blue/violet, SSAO on, SDFGI on but switchable, subtle glow, depth fog plus aerial perspective. Sun at ~30°, 300 m shadows. Project: MSAA 3D 4x, shadow atlas 4096.
- Phase 2 – Zones & surfaces: four zones (desert, steppe, forest, coast) with soft transitions drive terrain colour; a stylized terrain shader adds soft noise variation; road ribbons get UVs and a road shader (colour variation, dusty edges); props get a subtle toon shading.
- Phase 3 – Vegetation: chunky low-poly meshes built in code (grass tufts, bushes, pines, round trees, cacti, palms, angular rocks); grass gets a wind vertex shader with a root→tip gradient; all scatter is bucketed into 250 m cells with visibility ranges; zone-dependent species.
- Phase 4 – Details & landmarks: rock arch, water tower, lighthouse; tyre/dust decals along roads; reflector posts on the road edges; final grade.

## Capabilities

### New Capabilities
- `world/island-zones`: the island's biome zones and how they blend.
- `world/stylized-surfaces`: how terrain, roads and props are shaded.
- `world/island-landmarks`: orientation landmarks on the island.
- `world/roadside-details`: decals and roadside markers.

### Modified Capabilities
- `world/desert-atmosphere`: stylized palette, sky, shadows, fog, GI/AO, environment as a resource.
- `world/desert-vegetation`: low-poly species per zone, wind on grass, culling in cells.

## Impact

- Scenes: `island.tscn` (WorldEnvironment, sun). `main.tscn` keeps its current look (it does not assign the environment resource).
- Scripts (shared with the team): `scripts/world/desert_atmosphere.gd`, `scripts/world/island/island_heightfield.gd` (colour only, heights untouched), `island_terrain.gd`, `island_roads.gd`, `island_highway.gd`, `island_camps.gd`, `island_scatter.gd`, `island_backdrop.gd`, `island_world.gd`; new `island_zones.gd`, `island_meshes.gd`, `island_landmarks.gd`, `island_details.gd`, `island_materials.gd`.
- `project.godot`: rendering settings only. Godot 4.8 (project already migrated; the upgrade diff stays out of these commits).
- Must stay unchanged: `carscript.gd`, `CameraFollowCar.gd`, everything in `vehicles/`, drivetrain/vehicle scripts, and every existing collision shape (terrain, roads, boulders, props). New landmarks get their own simple colliders.
- No plugins, no downloads: shaders and meshes are written in the project.
