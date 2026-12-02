# Design

## Context

`scripts/world/highway.gd` builds the whole highway from exports in `_ready()`: a terrain slab, a `30.6 × 4000 m` asphalt deck, lane markings, six exits, guardrails with a gap per exit, and MultiMeshes of dashes, rail posts and district buildings. `main.tscn` holds a single `Highway` node with no export overrides, so every tunable is the script default.

The exit code this change replaces does three things that do not survive a closer look:

- **The ramp is a rotated box.** `_build_exits()` starts the ramp at `x = ±11.3` - inside the deck - and lays a `7.5 × 260 m` box across it at `8°`. Because the box is 7.5 m wide, its body straddles the rail line (`x = ±15.39`) for about 29 m of travel, which is why `exit_gap_after` had to be `75 m`. Nothing tapers, so the exit begins as a full-width ramp butting into the shoulder.
- **The avenue is centred on the ramp end but not aligned with it.** It is an unrotated `12 × 200 m` box at the ramp end, so the ramp arrives at `8°` and the avenue continues at `0°` with a 1.7 m skew at the joint, and the district is laid out around the ramp end rather than along the avenue.
- **The outer edge line is one 4000 m box per side.** It runs straight across every exit mouth, so a painted line closes each exit.

Ground collision top is `y = 2.0`, road visuals sit at `surface_height = 2.01`, `marking_lift = 0.012` keeps paint above asphalt, and the car spawns at `x = 7.4`.

## Goals / Non-Goals

**Goals:**

- Every exit is one continuous, tapered surface from the through lane to the end of its avenue, with no coplanar overlap and no visible step.
- The guardrail opening matches the ramp footprint instead of two fixed numbers.
- The exits are painted open, and the districts fit inside the existing world walls with no buildings silently dropped.
- The highway carries a median barrier, median lighting and an exit sign per exit, all generated from exports.

**Non-Goals:**

- No elevation change, no bridges, no moving traffic.
- No shadow-casting or night-time lighting.
- No change to the deck, the car, its physics, the input actions or `main.tscn`.

## Decisions

### D-1 Build exits from a station strip, not rotated boxes

**Decision:** An exit is described by a list of stations `{z, inner_x, width}` and built as one triangle strip per surface:

- **Deceleration lane:** `z` from `exit_z - exit_taper_length` to `exit_z`, `inner_x = deck_edge`, `width` from `0` to `ramp_mouth_width`. Its outer edge is the gore line.
- **Ramp:** `z` from `exit_z` to `exit_z + ramp_length`, `inner_x = deck_edge + (z - exit_z) * tan(ramp_angle_degrees)`, `width` from `ramp_mouth_width` to `avenue_width`.
- **Avenue:** `z` for `avenue_length` more, same `inner_x` as the ramp end, `width = avenue_width`.

Every surface (asphalt, edge lines, the gore line) is derived from that one station list, and the stations are stepped by `ramp_step` (`10 m`).

**Rationale:** Strips give an exact, watertight surface with no coplanar overlap, so the z-fighting lifts (`avenue_lift`, `ramp_lift`) disappear from the exit path - only one strip ever covers a point. The station list is also the natural source for the paint and for the rail gap: one description, three consumers. A rotated-box ramp cannot taper at all.

**Alternatives:** keep the rotated box and add a separate gore triangle - still leaves the box straddling the rail and the avenue skew; build a real curve with `Path3D`/`Curve3D` and a generated mesh - the right tool for a road with elevation, but this road is flat and straight, so a station strip is the same result with a tenth of the machinery.

### D-2 Strip material with back-face culling disabled

**Decision:** The asphalt and paint used by strips are separate `StandardMaterial3D` instances with `cull_mode = CULL_DISABLED`.

**Rationale:** A `SurfaceTool` triangle strip is a single-sided sheet whose winding is easy to get backwards and impossible to verify in a headless run. Disabling culling removes that failure mode for the cost of a few dozen flat quads. The box surfaces keep the normal culled materials.

**Alternatives:** get the winding right and cull - a rendering bug nobody would catch without a display; `CSG`/`ArrayMesh` with explicit normals - still winding-sensitive.

### D-3 The ramp's avenue runs parallel to the highway, and the exit is sized to fit the world

**Decision:** The ramp keeps a constant `ramp_angle_degrees` (`8°`) for `ramp_length = 230 m`, and its avenue then runs parallel to the highway for `avenue_length = 200 m`. `row_spacing` drops from `34 m` to `30 m`.

**Rationale:** The highway sits in a `249 m` wide walled corridor, and the exit has to fit an avenue plus a district on the far side. At `ramp_length = 260` the ramp reaches `36.5 m` out, the avenue centre lands at `x = 57.8`, and the far urban row's outer edge reaches `125.8 m` - past the `118.5 m` build limit, so `_build_district()` would silently skip those buildings and leave holes in the row. At `230 m` the avenue centre is `53.6 m` and with `30 m` row spacing the furthest urban building edge is `117.6 m`, inside the limit. Running the avenue parallel to the highway (rather than extending the `8°` bearing) is what keeps the district from marching further outward, and it means the district code can stay axis-aligned.

**Alternatives:** widen the world - the walls and ground are the existing scene's shape and are not this change's to move; shrink building rows arbitrarily - drops lots or leaves a gap in the district; let the exit road run at 8° for its whole length - the district leaves the map.

### D-4 Derive the guardrail gap from the taper and a clearance

**Decision:** Replace `exit_gap_before` / `exit_gap_after` with `exit_taper_length` (`70 m`) and `rail_clearance` (`6 m`). For an exit, the rail on that side stops at `exit_z - exit_taper_length - rail_clearance` and resumes at `exit_z + rail_clearance`.

**Rationale:** The opening has to cover the taper, because the deceleration lane is outside the rail line from the moment it starts. On the far side it only has to reach the point where the ramp's inner edge has cleared the rail: the rail occupies `x = 15.30..15.48`, the ramp's inner edge leaves the deck edge at `15.30` and gains `tan(8°) = 0.14 m` per metre, so it is clear `1.3 m` after the exit point; `6 m` gives `16.14 m`, with margin. The old `75 m` hole was an artefact of the wide rotated box and left a long stretch of unguarded shoulder.

**Alternatives:** keep the two numbers and retune them by hand - works today but silently breaks if the ramp length or angle changes, which is exactly what went wrong once already.

### D-5 Furniture as instanced geometry, with emissive heads instead of light nodes

**Decision:** The median barrier is two boxes (a `0.6 × 0.35 m` base and a `0.32 × 0.55 m` cap) running the full length, with one box collider. The lighting is a MultiMesh per part - tapered pole, cross arm, lamp head - with `emission_enabled` on the head material and no `OmniLight3D`. The exit signs are boxes plus two `Label3D` children on each panel.

**Rationale:** About 57 lamp posts down a 4 km highway would be a meaningful cost as real lights, and a daytime scene does not need them lit; emissive heads read as lights without the cost. The barrier gets one long collider because the guardrails already prove Jolt handles long static boxes and there is no reason for 500 segment bodies. `Label3D` is the only way to get readable sign text without importing a font asset.

**Alternatives:** `OmniLight3D` per lamp - tens of dynamic lights, shadows or not; a shared `Label3D` texture atlas - pre-rendered text needs an asset and a font; primitives only, no text - a green panel with no destination is not a sign.

### D-6 Signs face the carriageway they serve

**Decision:** The gantry for an exit replaces the `sign_lead_distance` (`60 m`) of shoulder before the taper with a post on the median side (`x = ±1.4`) and one on the outer shoulder (`x = ±14.9`), a beam between them, and a `6 × 2 m` panel centred over the carriageway. The `+Z` exits (`side = +1`) build their panels rotated `180°`, so the text faces `-Z` traffic; the `-Z` exits face `+Z`.

**Rationale:** The highway is a divided road: `side = +1` exits belong to the carriageway that travels `+Z`, so a sign readable by that traffic must face the other way. `Label3D` faces `+Z` by default, so the rotation is all that is needed, and text stays readable because a half turn about `Y` mirrors the facing, not the glyphs.

**Alternatives:** billboard labels - they would swing to face the camera and read backwards from the far side; place one gantry over both carriageways - twice the sign for one exit, and wrong for the direction that has no exit there.

### D-7 Paint the exit edges from the same stations

**Decision:** The solid outer edge line at `±12.8 m` is built in segments that skip each exit's taper and clearance, the tape's outer edge is painted from the taper stations, and the ramp and avenue get a `0.2 m` line inset `0.5 m` from each edge, all at `marking_lift` above the asphalt.

**Rationale:** The mark that makes an exit read as open is the break in the through edge line, and it comes free once the stations exist. Deriving the ramp lines from the same stations guarantees they follow the taper exactly.

**Alternatives:** leave the long edge line and rely on the asphalt alone - the exits stay painted shut, which is the complaint.

## Measured (headless, temporary harness instancing `main.tscn`)

Harness: `--headless --fixed-fps 60 res://harness.tscn`, instancing `main.tscn`, reading the generated nodes and driving the car with `accelerate` held from spawn.

| Check | Result |
| --- | --- |
| Project load (`--headless --quit`) | exit status 0, no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines |
| Exports at runtime | `ramp_length 230`, `ramp_width 7.5`, `ramp_angle 8`, `taper 70`, `clearance 6`, `avenue 12 × 200`, `light_spacing 70`, `barrier_height 0.9`, `sign_lead 60`, `row_spacing 30` |
| Exit surfaces | 24 strips: 6 exits × (asphalt, gore line, inner edge line, outer edge line) |
| Exit asphalt footprint | `x = 15.3 .. 59.6` (never over the deck), `z = exit - 70 .. exit + 430` |
| Exit asphalt vertices | `300` per exit - `43` stepped ramp/avenue quads plus the `7` taper quads |
| Left rail | `-1576..-1494`, `-376..-294`, `824..906` gaps around exits `-1500`, `-300`, `900` |
| Right rail | `-976..-894`, `224..306`, `1424..1506` gaps around exits `-900`, `300`, `1500` |
| Median barrier | one collider, `0.6 × 0.9 × 4000` at `x = 0` |
| Lighting | `57` poles, `57` arms, `114` lamp heads, no light nodes |
| Signs | `12` labels: `EXIT 1..6` with `URBAN` / `SUBURBAN` |
| Buildings | `60` colliders, inner edge `67.6`, outer edge `117.4` against a `118.5` limit - none dropped |
| Static bodies | `81` = `8` rails + `60` buildings + `1` barrier + `12` sign posts |
| Drive test | `44.7 km/h` after `3 s` at `6433 RPM`, `x` constant at `7.4`, same as before the change |

- **The rail gap matches D-4 exactly.** Each gap starts `76 m` (`70 + 6`) before its exit and ends `6 m` after it, and the rail runs unbroken everywhere else.
- **The exit surface starts on the deck edge and never crosses it.** The asphalt minimum `x` is `15.3` for every exit, so the strip only adds surface outside the road, with no coplanar overlap to fight with the deck.
- **Every lot fits.** The furthest urban edge is `117.4 m`, inside the `118.5 m` build limit, and no building's inner edge is closer to the centreline than `67.6 m` - `8 m` outside the avenue's outer edge.
- **The car is unaffected.** The same launch from spawn reads `44.7 km/h` at `3 s` with `x` unchanged, so the furniture and the rebuilt exits add no collision in the lane.
- **Deviations:** none between predicted and measured geometry. Appearance is not measured - see the playtest list in `tasks.md`.

## Risks / Trade-offs

- **The visual result is unverified.** This machine has no display and Godot runs headless, so nothing about how the highway looks - barrier proportions, lamp spacing, sign legibility - has been seen. → The measurements below pin the geometry; the playtest list in `tasks.md` is where appearance gets judged, and every piece of furniture is an export.
- **The far urban row is within `1 m` of the build limit.** At maximum urban size the furthest building edge lands at `117.6 m` against a `118.5 m` limit. → Both `row_spacing` and `ramp_length` are exports; increasing either must be checked against `world_width`.
- **`Label3D` needs a font.** The project has no font asset, so the signs rely on Godot's built-in default font. → Falls back cleanly rather than failing, and the panel is still a readable green sign shape.
- **Strips are single-sided by choice.** Materials disable culling, so a strip seen from below doubles its fill. → Irrelevant: nothing in the scene is under the asphalt.
- **The avenue meets the ramp at an `8°` elbow.** Coplanar, same material and continuous, so only the painted edge kinks. → Accepted: it reads as the turn off the slip road.

## Migration plan

One file, one commit: `scripts/world/highway.gd`. If the exits look wrong, `ramp_length`, `ramp_angle_degrees`, `exit_taper_length` and `rail_clearance` restore a usable layout without touching code; reverting the commit restores the previous rotated-box exits and the fixed `15 m` / `75 m` rail gap.
