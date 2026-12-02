# Proposal

## Why

The procedural highway (`scripts/world/highway.gd`) added the road deck, lane markings, guardrails and six exits, but it is still a bare ribbon of asphalt: no lighting, no barrier between the carriageways and no sign telling a driver where an exit goes. The exits themselves read as a flat 7.5 m strip laid across the shoulder at 8°, with a 75 m hole cut in the guardrail and a hard step where the ramp meets the avenue - and the solid outer edge line runs straight across every exit mouth, so the exits look painted shut.

This change dresses the road and rebuilds the exit geometry so an exit looks and drives like an exit: a deceleration lane that opens out of the shoulder, a ramp that widens into the avenue it feeds, painted edges along the whole way, and a guardrail gap derived from the actual ramp footprint instead of two fixed numbers.

## What Changes

- **Median barrier.** A concrete barrier runs the length of the median at `x = 0` (`0.9 m` tall, `0.6 m` at the base) with a static collider, so the two carriageways are separated instead of sharing one open sheet of asphalt.
- **Street lighting.** A line of lamp posts down the median every `70 m`: tapered pole, a cross arm over each carriageway and an emissive lamp head. No shadow-casting lights are added; the heads are emissive only, so the headless and low-end cost stays flat.
- **Exit signs.** Each exit gets a gantry over its carriageway `130 m` before the exit: two posts, a beam and a green panel with `EXIT n` and the district type (`URBAN` / `SUBURBAN`) on it. The panel faces the traffic that uses that exit - the `+Z` carriageway's gantries face `-Z` and the `-Z` carriageway's face `+Z`.
- **A deceleration lane at every exit.** The exit asphalt no longer begins at the deck edge as a 7.5 m strip: a taper opens from a point at the road edge over `exit_taper_length` (`70 m`) to the `7.5 m` ramp mouth, and the ramp then runs `230 m` while widening to the `12 m` avenue width. The taper, ramp and avenue are one continuous ribbon, so there is no step or skew at the avenue junction.
- **The outer edge line breaks at exits.** The solid line at `±12.8 m` is drawn in segments that stop at the taper and resume after the exit, and the taper's outer edge is painted, so the deceleration lane reads as open. Both edges of the ramp and the avenue are painted too.
- **Guardrail gaps follow the ramp.** `exit_gap_before` / `exit_gap_after` are replaced by `exit_taper_length` plus `rail_clearance` (`6 m`): the rail stops `6 m` before the taper starts and resumes `6 m` after the exit point, where the ramp has already cleared the rail line. The `75 m` hole (and the unpainted stretch of rail it left) is gone.
- **Districts sit along the avenue.** The district is centred on the avenue instead of the ramp end, so buildings flank the avenue the car arrives on rather than clustering at the highway edge, and `row_spacing` drops from `34 m` to `30 m` so every lot stays inside the world's build limit.
- **Nothing about the car changes.** `carscript.gd`, the drivetrain, the physics setup, the input actions, the deck dimensions and the existing ground and wall collision are untouched. Every new tunable is an `@export` on `Highway`.

### Not in this change

Traffic, moving vehicles, gantry-mounted signage elsewhere, road lighting that casts light at night, tunnels, bridges, terrain relief, and any change to the drivable surface or its collision.

## Capabilities

### New Capabilities

- `world/highway-exits`: how an exit leaves the highway - the deceleration taper, the ramp's width and bearing, its painted edges, the guardrail gap around it and the district it leads to.
- `world/highway-furniture`: what stands on the highway besides the road - the median barrier, the street lighting and the exit signs.

### Modified Capabilities

None. The only existing specs are under `drivetrain/` and this change does not touch vehicle behaviour.

## Impact

- **`scripts/world/highway.gd` - the only script changed.** Adds the furniture exports (`barrier_*`, `light_*`, `sign_*`), the exit-layout exports (`exit_taper_length`, `rail_clearance`, `ramp_step`, `edge_line_inset`) and the strip helpers (`_add_plan_strip`, `_ramp_stations`); replaces `_build_exits()` and the guardrail gap maths; adds `_build_median_barrier()`, `_build_lighting()`, `_build_exit_signs()` and `_build_ramp_markings()`. `exit_gap_before`, `exit_gap_after` and `avenue_lift` are removed - nothing overrides them in `main.tscn`.
- **`main.tscn`.** Unchanged by this change (the `Highway` node and its script reference already exist); it is committed with the highway work it belongs to.
- **`carscript.gd`, `scripts/vehicle/**`, `project.godot`.** Untouched. No new input actions, no colliders added to the car, no change to the road deck or the ground collision.
- **Performance.** Everything is still built once at `_ready()` from MultiMeshes and a handful of strips; the furniture adds about 57 lamp posts, one barrier and six gantries. No `OmniLight3D` is created, so no extra shadow or light cost.
- **Preserved behaviour.** Starting position, deck width and length, lane and median marking positions, guardrail geometry, district sizes and colours, world seed, and the car's handling are unchanged.
