# Proposal

## Why

Phase 2 of the low-poly look (docs/ART_STYLE.md): faceted terrain, with mountains made of large, clearly visible triangles and one palette colour per face.

## What Changes

- `IslandHeightfield._facet_mountains()`:
  - Steep ground is laid onto planar triangles 3 cells (37.5 m) wide, split on the same diagonal as the chunk meshes, and blended in by slope.
  - It runs after camps and sites are flattened and before the roads are carved, so pads and roads stay as they were.
  - The heights themselves change, so the meshes, the collision, `get_height` / `get_surface_height` and every prop placement agree.
- `lowpoly_terrain.gdshader` replaces `stylized_terrain.gdshader` in `island_terrain.tres` (chunks, far tiles, backdrop):
  - flat normals from view-space derivatives;
  - one palette colour per face, from the nearest palette ground tone to the zone's vertex colour, with 15 % of faces one tone lighter or darker;
  - steep faces get rock bands by face height (`MESA`, `MESA_LIGHT`, sometimes `SAND_WARM` / `ROCK_RED`, `ROCK_DARK` on cliffs);
  - dry lakes are salt and wet sand.
  - Colour choices use the per-face vertex normal (a flat varying), so they never flicker per pixel.
  - No grain, noise patches or crack textures.
- Load time:
  - `IslandRoads` computes the ground colour once per ribbon grid vertex instead of up to 6 times per vertex.
  - Asphalt clearance uses a 40 m grid instead of all segments.
  - The road meshes are byte-identical (vertex and colour checksum compared). Roads build in 1.1 s instead of 2.0 s.

## Capabilities

### New Capabilities
- `art/terrain`

## Impact

Shared files: `island_heightfield.gd`, `island_roads.gd`, `resources/materials/island_terrain.tres`. `stylized_terrain.gdshader` is removed.
