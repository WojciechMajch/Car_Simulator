# Design

## Layout (yard space, floor top y = 0.15)

| Area | Rect (x, z) | Use |
| --- | --- | --- |
| Clear: red zone + way | x -11.4..2, z -32.3..-8.7 | nothing solid |
| Clear: drive | x 2..31.6, z -32.3..32.3 | nothing solid |
| Clear: bay rows | x 14..31.6, all z | nothing solid |
| Clear: gate | x 31.6..32.9, z ±8.95 | nothing solid |
| North / south strip | x -6..14, beyond z ±32.6 / ±34.4 | wreck rows |
| North / south corner | x -31.2..-6.6, beyond z ±34.4 | crane + pile / crusher + flattened stacks (side from seed) |
| Front strip | x -6.2..-4, z 1.4..31 | tyres, barrels |
| Shack | x -6.3..1.5, z -7.6..0.6 | office with the counter, door to the red zone |

`JunkyardDecor.layout_problems()` checks every collider footprint against the clear zones and the walls; the test also queries the physics space.

## Seed

`Junkyard.get_variation_seed()` (hash of the site name) + `SEED_SALT`. The first draws pick the palette and the crane corner; the salt was chosen so the three current yards get three palettes and both corners. The build is deterministic (one RNG, fixed order).

## Rendering

- Sheets, gate, crane, crusher, shack: two ArrayMeshes plus the crane mesh, vertex coloured, `sheet_metal.gdshader` (paint from colour, rust from alpha as streaks near the ground). Wrecks keep `SalvageMeshes.material()` like the island wrecks.
- MultiMesh per wreck mesh, tyres, barrel colour, junk part, oil. Ranges: wrecks 900 m, props 320 m, junk/oil 130–160 m.
- Floor: surface override on the model's floor with `junkyard_ground.gdshader`: dark asphalt texels become dirt and gravel, lines and red stay.
- Lamps: 6 wall floodlights + porch light (SpotLight3D, no shadows, distance fade). The office has an always-on omni light.

## Cost

About 160 ms to build one yard at load, ~15k triangles of sheets per yard.
