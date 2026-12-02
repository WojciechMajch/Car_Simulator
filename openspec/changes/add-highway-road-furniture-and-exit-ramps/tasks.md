# Tasks

Every step leaves the project loadable and drivable.

Headless load check used throughout (Godot 4.7.2 on `PATH`):

`godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` - passes only if the exit status is 0 and the log has no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect the current highway and exit code

- [x] 1.1 Re-read `scripts/world/highway.gd` and the `Highway` node in `main.tscn`: confirmed the exit is a rotated `BoxMesh`, the avenue is unrotated at the ramp end, the outer edge line is one 4000 m box per side, and nothing in the scene overrides an export.
- [x] 1.2 Recorded the constants the geometry depends on: `_half_width = 15.3`, lane edge `12.8`, median edge `2.0`, rail centre `15.39` (`15.30..15.48`), `surface_height = 2.01`, world half width `124.5`, build limit `118.5`.
- [x] 1.3 Confirmed the exit gap arithmetic that the new ramp changes: the rotated box straddles the rail for about 29 m, which is what `exit_gap_after = 75` was covering.

## 2. Rebuild the exit surface

- [x] 2.1 Added `exit_taper_length`, `ramp_step`, `edge_line_inset` and `rail_clearance` exports, set `ramp_length = 230`, and removed `exit_gap_before`, `exit_gap_after` and `avenue_lift`.
- [x] 2.2 Added `_ramp_stations()` returning the `{z, inner_x, width}` list for the taper, the ramp and the avenue in one pass.
- [x] 2.3 Added `_add_plan_strip()` (triangle strip from inner/outer point arrays, cull-disabled material) and built the exit asphalt from it, replacing the rotated box and the separate avenue box.
- [x] 2.4 Moved the exit collection before the markings so the paint and the guardrail can both use the exit list.

## 3. Paint the exits

- [x] 3.1 Broke the solid outer edge line at `±12.8` into segments that skip each exit's taper and clearance.
- [x] 3.2 Painted the taper's outer edge (gore line) and both edges of the ramp and avenue from the same stations, inset `0.5 m`, `0.2 m` wide.

## 4. Guardrail gaps from the ramp footprint

- [x] 4.1 Replaced the fixed before/after gap with `exit_z - exit_taper_length - rail_clearance` and `exit_z + rail_clearance`, keeping gaps sorted per side and the rail continuous elsewhere.

## 5. Districts along the avenue

- [x] 5.1 Centred the district on the avenue midpoint instead of the ramp end.
- [x] 5.2 Reduced `row_spacing` to `30 m` so the furthest urban lot edge stays inside the `118.5 m` build limit, and confirmed no lot is skipped for all six exits.

## 6. Road furniture

- [x] 6.1 Median barrier: base and cap boxes along the full length at `x = 0` with one box collider, from `barrier_*` exports.
- [x] 6.2 Lighting: pole, cross arm and emissive lamp head MultiMeshes at `light_spacing = 70 m`, no light nodes.
- [x] 6.3 Exit signs: two posts, a beam and a `6 × 2 m` green panel per exit, `60 m` plus the taper before the exit, with `EXIT n` and `URBAN`/`SUBURBAN` labels, rotated to face the carriageway that uses the exit.
- [x] 6.4 Added the barrier, lighting and sign colours to the `Look` group and checked that every new value is an `@export`.

## 7. Verification (headless)

- [x] 7.1 Project loads headless with exit status 0 and no script, parse or invalid-property errors.
- [x] 7.2 Harness reads back the generated geometry: deck size unchanged, six exits, each with a taper, a ramp and an avenue strip whose widths run `0 -> 7.5 -> 12`, ramp end at about `x = 47.6`, avenue end 200 m further along Z.
- [x] 7.3 Harness checks the rail gap for an exit is `exit_taper_length + rail_clearance` wide on the before side and `rail_clearance` on the after side, and that the rail is continuous away from exits.
- [x] 7.4 Harness counts the furniture: 57 lamp posts, one barrier with a collider, six gantries with the right facing per side.
- [x] 7.5 Harness drives the car from spawn down the highway and confirms the drivable surface, collision and speed are unchanged by the furniture.
- [x] 7.6 Harness confirms every district is fully built (no lot dropped by the bounds check) and that the furthest lot edge is inside the build limit.
- [x] 7.7 Filled in the measured section of `design.md` with the harness results.

## 8. Manual playtest - needs manual playtest

The agent cannot see the scene. Report these, do not tick them on the agent's word.

1. Drive a full length of the highway: do the median barrier, lamp posts and sign gantries look correctly sized and spaced, and do the lamp heads read as lights rather than glowing boxes?
2. Approach an exit: does the deceleration lane open smoothly out of the shoulder, is the painted edge line correctly broken, and does the ramp read as an exit rather than a strip pasted on?
3. Take an exit: is the ramp surface continuous into the avenue, does the `8°` elbow at the junction look like a turn rather than a glitch, and do the painted edges follow the whole way?
4. At the district: do the buildings flank the avenue on both sides with none clipping the world walls?
5. Check the exit sign from both directions: is `EXIT n` / `URBAN` / `SUBURBAN` legible, and does each sign face the traffic that uses that exit?
6. Drive into the median barrier and along the guardrail: does the barrier stop the car, and are there no gaps in the rail away from exits?
