# Tasks

Every step leaves the project loadable. The terrain is in place before the scatter reads it, and the scene nodes are wired before anything builds.

**Note for this environment:** `godot` is not on `PATH` here, so nothing was parsed, rendered or driven. Every visual and driving claim is `needs manual playtest`.

## 1. Inspect the existing world

- [x] 1.1 Confirm the ground and walls: `main.tscn`'s `Ground` box is `250 x 5 x 4000` with its top at `y = 2.0`, and the four invisible walls sat at `x = ±124.7` and `z = ±2000`, `7 m` tall.
- [x] 1.2 Confirm what the highway assumes: `scripts/world/highway.gd` lays a `world_width` (`249 m`) strip at `surface_height` (`2.01`), puts exits every `600 m` and places district buildings out to about `x = ±122`.
- [x] 1.3 Confirm no existing terrain system to replace: there is no height map, terrain script, vegetation or `Environment` resource; `WorldEnvironment` is empty and the `DirectionalLight3D` casts no shadows.
- [x] 1.4 Confirm the vehicle needs no change: `carscript.gd` applies one central force, does not sample the ground, and its collider rests on the static ground box.

## 2. Build the terrain generator

- [x] 2.1 `scripts/world/terrain.gd` (`class_name DesertTerrain`) owns a seeded height grid and the `get_height()`, `get_normal()`, `is_on_road()` and `get_scrub_density()` read API. Verify `grep -n "func get_height\|func get_normal\|func is_on_road\|func get_scrub_density" scripts/world/terrain.gd` returns all four.
- [x] 2.2 World, corridor, plains, mesa, valley, riverbed, track and material values are all `@export` with defaults matching the design. Verify `grep -c "@export" scripts/world/terrain.gd` is non-zero and every export is in a named group.
- [x] 2.3 Mesas are flat-topped discs with a warped rim, a `smoothstep` cliff and ridged gullies, composited by maximum and never lowering ground above the top. Verify `grep -n "mesa_plateau\|mesa_edge_warp\|mesa_rim_roughness\|_apply_mesa" scripts/world/terrain.gd`.
- [x] 2.4 Valleys and riverbeds are carved before the mesas are composited, and the riverbed mask also drives the sediment colour and the fertility field. Verify `_riverbed_mask` is called from `_natural_height`, `_vertex_color` and `get_scrub_density`.
- [x] 2.5 The corridor is exactly `ground_level` inside `corridor_width` and blends over `corridor_blend`. Verify `_apply_corridor()` reads `ground_level`, `corridor_width` and `corridor_blend` and returns `ground_level` before the blend.
- [x] 2.6 The surface is `ArrayMesh` chunks with smooth grid normals, vertex colours from the palette, and one `ConcavePolygonShape3D` per chunk. Verify `grep -n "ARRAY_COLOR\|ConcavePolygonShape3D\|_grid_normal" scripts/world/terrain.gd`.

## 3. Add the tracks

- [x] 3.1 Each side gets `tracks_per_side` tracks, the first gravel and the rest dirt, starting at the corridor edge. Verify `_build_tracks()` loops both signs and `TrackSurface` picks width and material.
- [x] 3.2 Track lines are Catmull-Rom splines through nine wandering controls, sampled every `track_step`. Verify `_make_track()`, `_sample_spline()` and `_catmull_rom()`.
- [x] 3.3 Track heights sample the terrain, are smoothed over a window and forward-clamped to `max_track_grade`. Verify `_grade_track()` uses `max_track_grade * track_step`.
- [x] 3.4 Tracks are carved as a flat bench with a blended shoulder, the bench is recorded in `_road_mask`, and a ribbon is drawn `road_lift` above it. Verify `_carve_track()` writes `_heights` and `_road_mask`, and `_build_road_meshes()` draws one ribbon per track.
- [x] 3.5 Dirt tracks get two ruts. Verify `_build_road_meshes()` calls `_build_road_ribbon()` twice more with `_rut_material` for `TrackSurface.DIRT`.

## 4. Scatter the vegetation

- [x] 4.1 `scripts/world/desert_scatter.gd` (`class_name DesertScatter`) has an `@export var terrain: DesertTerrain` and calls `terrain.build()` before anything else. Verify `grep -n "terrain.build()" scripts/world/desert_scatter.gd`.
- [x] 4.2 Bush, shrub, dead tree, grass and rock meshes are built once and drawn with `MultiMeshInstance3D`, with per-instance yaw, scale and colour. Verify `grep -n "MultiMeshInstance3D\|set_instance_color\|use_colors" scripts/world/desert_scatter.gd`.
- [x] 4.3 Placement rejects the corridor, tracks, steep slopes and out-of-band elevation, and samples the terrain height and normal. Verify `_scatter()` reads `is_on_road`, `get_height`, `get_normal` and `get_scrub_density`.
- [x] 4.4 Grass casts no shadows. Verify `_add_multimesh(..., false)` is the grass call and the other types pass `true`.

## 5. Build the atmosphere

- [x] 5.1 `scripts/world/desert_atmosphere.gd` builds the `Environment`, `Sky` and `ProceduralSkyMaterial` in code on the existing `WorldEnvironment`. Verify `grep -n "Environment.new\|Sky.new\|ProceduralSkyMaterial.new" scripts/world/desert_atmosphere.gd`.
- [x] 5.2 The sun is placed from `sun_elevation_degrees`/`sun_azimuth_degrees`, is warm, and casts shadows with four splits. Verify `_apply_sun()` sets `shadow_enabled = true` and `SHADOW_PARALLEL_4_SPLITS`.
- [x] 5.3 Fog is aerial-perspective with height haze, and the grade is ACES with saturation below `1.0`. Verify `fog_aerial_perspective`, `fog_height`, `TONE_MAPPER_ACES` and `color_saturation = 0.9`.
- [x] 5.4 No weather, clock or time progression is added. Verify `grep -in "weather\|time_of_day\|day_night" scripts/world/desert_atmosphere.gd` only appears in comments about scope.

## 6. Wire the scene

- [x] 6.1 `main.tscn` gains `DesertTerrain` and `DesertVegetation` after `Highway`, with `terrain = NodePath("../DesertTerrain")`, plus the three scripts as `ext_resource`s. Verify `grep -n "DesertTerrain\|DesertVegetation\|1_terr\|1_veg" main.tscn`.
- [x] 6.2 `WorldEnvironment` gains the atmosphere script and `sun = NodePath("../DirectionalLight3D")`, with `node_paths` listing `sun`. Verify `grep -n "1_atm\|sun = NodePath" main.tscn`.
- [x] 6.3 `Wall2`/`Wall4` move to `x = ±499`, `Wall1`/`Wall3` widen to `1000 m`, and all four become `120 m` tall spanning `y = -40..80`. Verify `grep -n "Transform3D(1, 0, 0, 0, 120, 0, 0, 0, 4000\|Transform3D(1000, 0, 0, 0, 120" main.tscn` and that the old `124.69` is gone.
- [x] 6.4 `highway.gd`'s flat verge changes from green to dry sand; nothing else in the highway is touched. Verify `git diff scripts/world/highway.gd` is the one colour line.

## 7. Verification

- [x] 7.1 Every `res://` path in `main.tscn` resolves and no `unique_id` is duplicated. Checked with a script over the scene file.
- [x] 7.2 The three new scripts are tab-indented with no space-indented code and balanced brackets. Checked with a script; no Godot parser available.
- [x] 7.3 The corridor contract matches the scene: `corridor_width` is `250` and `ground_level` is `2.0`, the same as the `Ground` box, and the highway strip is `249` wide inside it.
- [x] 7.4 The existing drivetrain, audio and input files are untouched: `git status` lists only `main.tscn`, `highway.gd` and the new world files.
- [ ] 7.5 Headless load: `godot --headless --quit --path .` exits `0` with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines. Not run: `godot` is not on `PATH` here.
- [ ] 7.6 Visual and driving pass. Not run: needs a display and a playtest.

### Needs manual playtest

1. Launch: the highway, exits and districts must look and drive exactly as before, with the desert now visible beyond the flat verge.
2. Look down the highway: mesas must read as flat-topped rock with steep eroded sides, not smooth hills, and the far end must fade into haze.
3. Check the seam at the corridor edge: drive off the flat verge; the ground must rise smoothly with no visible lip, crack or floating strip.
4. Drive a gravel track from each side: it must stay on the ground, be climbable, and meet the corridor without a step.
5. Drive a dirt track: narrower, darker, with visible ruts; check it does not clip into the terrain on a bend or a slope.
6. Climb a mesa by a track: the top must be flat enough to drive across, and the way back down must not be a cliff you cannot stop on.
7. Check the map edges: the car must not be able to leave the world over a mesa now that the side walls are further out and taller.
8. Check vegetation: none on the highway verge, none on the tracks, none on cliff faces, and visible density in the dry washes. Look for floating or buried instances.
9. Check lighting: long warm shadows, dust haze in the low ground, no saturated orange on the sandstone. Tune `sun_elevation_degrees`, `fog_density` and `color_saturation` if needed.
10. Check load time and frame rate: if the build pause or the draw cost is too high, raise `cell_size`/`chunk_size` or lower the scatter counts and note the numbers.
