# Design

## Context

- `island.tscn` holds the car, player, HUD, sun and a `WorldEnvironment` running `scripts/world/desert_atmosphere.gd`. `main.tscn` uses the same script.
- The map is generated at run time (and in the editor, `@tool`) by `IslandWorld` from `data/island_layout.json`. All meshes and materials are made in code or in `.tres` files under `resources/`.
- Godot 4.8 binary (`~/Downloads/Godot_v4.8-stable_linux.x86_64`, not on PATH). A full island build takes ~6–7 s headless.
- Style: stylized indie desert. No green, no realism, no downloaded assets.

## Goals / Non-Goals

**Goals:** a warm, readable, stylized desert; roads that sit cleanly in the ground and can be left anywhere; cover for gunfights; equal or better frame time; look tunable from `.tres` files.

**Non-Goals:** day/night or weather; changing `main.tscn`; touching vehicles, drivetrain or cameras; physics for small props (fences, bones, tumbleweeds stay visual).

## Decisions

- **Environment as `.tres`, script keeps the sun.** `desert_atmosphere.gd` gains `use_assigned_environment`; default off, so `main.tscn` is unchanged.
- **Custom sky shader** with gradient, sun glow and FBM clouds; clouds skipped in the cubemap pass. Horizon band and fog are sand coloured; ambient light is a slightly cool violet so shadows do not go black.
- **Zones** in `IslandZones`: four desert moods with noise-warped borders. They colour the floor, choose plant density and mark where dunes rise.
- **One height function.** Every change to the ground happens in `IslandHeightfield` before the chunks are built: natural relief plus dunes, camp pads, road beds (composed carving, flat bed of half width plus one cell diagonal, smoothstep embankment ≥ 6 m, two-way grade limit), then dry lakes (closed hollows below 43 m whose roads and camps stay ≥ 0.8 m above are filled flat). The chunk mesh and its `ConcavePolygonShape3D` come from the same vertex array.
- **Terrain shader**: vertex colours (alpha carries the lake-pan weight), soft patches and grain, horizontal strata on steep faces (bands by world height), a cellular crack pattern on the pans, cloud shadows.
- **Road ribbons** are dense (2.5 m) and sit a few centimetres above the surface triangle under each vertex; lesser roads stop at the asphalt's edge. Gravel shoulders run under the edges.
- **Meshes in code** (`IslandMeshes`): flat-shaded, vertex-coloured, one toon material for all. Boulders keep their old sphere collision; cover rocks, wrecks, drums and poles get trimesh or box collision from what is drawn.
- **Cells**: every scattered layer and every small prop layer is bucketed into 250 m cells, each a `MultiMeshInstance3D` at the cell centre with a visibility range. Grass shrinks out in its vertex shader. An emit-time filter against the exact road edges keeps everything off the roads without changing placement order.
- **Wind** in vertex shaders: grass bends, trees and bushes sway with a positional phase, tumbleweeds roll along a pre-checked level stretch and grow in/out at its ends.
- **Tyre surfaces** (from `main`): the grass query mesh is built from the dry-grass cluster centres.
- **Points of interest**: the gas station replaces the old highway fuel ruin; pumpjacks animate their crank, beam and pitman arms in `_process`.
- **Atmosphere** (`IslandAtmosphere`, game only): a full-screen heat-shimmer quad that distorts far ground in a band around the horizon; two world-space `GPUParticles3D` (dust motes, sand clouds) whose emitters follow the active camera. Both switchable from `IslandWorld`.

## Risks / Trade-offs

- [SDFGI on an 8 x 5 km map costs GPU time] → switchable in the `.tres`; first thing to turn off on weak GPUs.
- [Screen-reading shimmer pass draws over earlier transparent objects near the horizon] → it is drawn first among transparents and is transparent outside its band.
- [Terrain collision changes with dunes, lakes and road beds] → mesh and collision come from one height array; road ribbons are checked to never lie under the terrain; spawns are checked with a physics run.
- [No collision on fences, bones, tumbleweeds, plants] → intended: the map must stay drivable.
- [Visual quality needs eyes] → each step lists what to look at in the editor.
