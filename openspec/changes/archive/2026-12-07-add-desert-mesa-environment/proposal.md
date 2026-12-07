# Proposal: Large-scale desert mesa environment

## Why

The map is a 250 m wide, 4000 m long flat box with a highway on it. Anything off the road is the same green plane in every direction, so there is nowhere to explore, no landmark to navigate by and no reason to leave the pavement. The request is an American Southwest makeover: mesas and valleys, dry washes, sparse scrub, dirt and gravel tracks, and a real sky and sun, all of it drivable.

## What changes

- **A new `DesertTerrain` node** (`scripts/world/terrain.gd`) builds a seeded height field around the existing highway corridor: broad plains, flat-topped mesas with steep eroded cliffs, depressions, two meandering dry riverbeds, and a corridor that stays exactly at the old ground height so the highway, exits and districts are untouched.
- **Tracks leave the corridor on both sides.** Each side gets a gravel track and a dirt track generated as Catmull-Rom curves, smoothed to the terrain and limited to a `14%` grade, then carved into the height field with a bench and a blended shoulder. Dirt tracks carry two darker ruts.
- **Terrain materials are vertex colours**, not textures or region meshes: sand, hard-packed dirt, gravel, exposed rock, sandstone and riverbed sediment blend through noise, height and slope, with an exported palette.
- **A new `DesertScatter` node** (`scripts/world/desert_scatter.gd`) instances sparse bushes, shrubs, dead trees, dry grass and loose rock with `MultiMeshInstance3D`. Placement rejects steep ground, the corridor and the tracks, and follows a fertility field that favours the washes.
- **A new `DesertAtmosphere` component** (`scripts/world/desert_atmosphere.gd`) on the existing empty `WorldEnvironment` builds a warm sky, aerial-perspective and height fog, a desaturated ACES grade, and places the existing `DirectionalLight3D` low for long shadows with real shadows enabled.
- **The map is widened from `±124.7 m` to `±499 m`** by moving the two invisible side walls and enlarging all four boundary walls, so the car can leave the highway and explore the desert without falling off the world.
- **The highway keeps its flat verge**, but its `terrain_color` changes from green to dry sand.

## Impact

- `main.tscn`: three new `ext_resource` entries, `DesertTerrain` and `DesertVegetation` nodes, the environment script and sun path on `WorldEnvironment`, and new transforms for `Wall1`–`Wall4`. The car, drivetrain, audio, dashboard, ground collision and highway node are untouched.
- `scripts/world/terrain.gd` (new, `class_name DesertTerrain`).
- `scripts/world/desert_scatter.gd` (new, `class_name DesertScatter`).
- `scripts/world/desert_atmosphere.gd` (new).
- `scripts/world/highway.gd`: default `terrain_color` only.
- No changes to `carscript.gd`, the drivetrain, the audio scenes or `project.godot`; controls and physics are unchanged.

## Out of scope

- No settlements, gas stations, mining camps or other landmark buildings. The terrain leaves flat pads at the exits and flat mesa tops for them later.
- No caves or tunnels; rock outcrops are surface meshes only.
- No day/night cycle or weather system. The sun is one warm, low daylight setting with exports a later system can drive.
- No change to the highway's geometry or its flat carriageway, and no new economy or scavenging systems.

## Risks

- **Build cost.** The height field is sampled and meshed at load: about `161 000` grid points and `320 000` triangles, plus the scatter pass. Expect a noticeable one-off pause on a lower-end machine. Cell size, chunk size and every count are exports, so the cost can be dialled down.
- **Tracks can cut deep benches.** A route that crosses a mesa cliff is graded to `14%`, so the carve can be tens of metres deep and read as a slot canyon. This is dramatic rather than broken, but needs a drive.
- **The ground box still carries the corridor.** If the terrain corridor width ever stops matching `corridor_width` and the ground box, a seam could appear at the road edge; both default to `250 m` from the same centre.
- **No Godot binary here**, so nothing is parsed, rendered or driven in this change. The visual result and the drivability of every track are `needs manual playtest`.
