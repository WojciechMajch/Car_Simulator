# Proposal

## Why

Phase 1 of the low-poly look (docs/ART_STYLE.md): sky, sun and fog in the palette, and clouds as faceted meshes instead of noise.

## What Changes

- `island_environment.tres`:
  - The sky gradient runs from pastel blue (`SKY_TOP`) to a light horizon (`SKY_HORIZON`), with a sand band and a weaker sun glow.
  - The shader clouds are off (`cloud_opacity` 0).
  - Ambient light is cooler, and the fog colour is `SAND_LIGHT`. Contrast and saturation are toned down.
  - SDFGI is off: flat colours do not need it, and it was the largest GPU cost.
- `IslandClouds`: 64 chunky low-poly clouds (6 mesh shapes, flat bottoms) about 300 m up. They drift with the wind, wrap around a field larger than the map, are not touched by fog and cast no shadow.
- Sun: warm `#fff1dc`, 38° high (was 30°), soft shadows (blur 1.5), SSAO unchanged.

## Capabilities

### New Capabilities
- `art/sky-and-light`

## Impact

Shared files: `island.tscn` (sun colour and elevation), `island_world.gd` (builds the clouds), `resources/environment/island_environment.tres`.

Performance (1280×720, vsync off): load 9.2 s → 9.1 s. FPS: spawn 117 → 129, junkyard 140 → 173, desert 210 → 255.
