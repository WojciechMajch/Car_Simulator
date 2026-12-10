# Tasks

Every step leaves the project loadable and drivable. The chassis values move out of the controller in one step, with the resource repeating them exactly, so the sedan's tune is never in flight.

Headless load check used throughout (Godot 4.7.2; the binary here is `Godot_v4.7.2-stable_win64_console.exe`):
`"$GODOT" --headless --editor --quit --path .` - passes only if the exit status is 0 and the log has no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect before changing anything

- [x] 1.1 Re-read `carscript.gd`, `scripts/vehicle/drivetrain.gd`, `scripts/vehicle/engine.gd`, `scripts/vehicle/transmission.gd`, `scripts/vehicle/clutch.gd`, `main.tscn` and `project.godot`. Record the baseline: the nine chassis exports and Godot's `mass = 1200.0` scene property, with the drivetrain's own settings already on the `Engine`/`Clutch`/`Transmission` nodes of `drivetrain.tscn`.
- [x] 1.2 Confirm the chassis values are read only inside `carscript.gd`: `grep -n "steering_max_yaw_rate\|lateral_grip\|frontal_area\|brake_force" --include=*.gd -r .` returns only `carscript.gd` hits, and `main.tscn` overrides none of them. This is what makes "move them into a resource with identical defaults" behaviour-preserving.

## 2. The chassis resource

- [x] 2.1 Add `scripts/vehicle/vehicle_stats.gd`, `class_name VehicleStats extends Resource`, with exported mass, `steering_force`, `max_steering_yaw_rate`, `steering_full_yaw_speed`, `lateral_grip`, `brake_force`, `rolling_resistance_coefficient`, `drag_coefficient`, `frontal_area`, `rolling_epsilon`, and the four suspension values under a group documented as not applied yet. Defaults are the old export defaults; no engine or gearbox value appears in the file.
- [x] 2.2 Add `resources/vehicles/sedan.tres` with the baseline values value-for-value, and `resources/vehicles/rancher.tres` with a heavy, soft-steering, high-drag tune. Verify both load and report the right class: a headless script loading each prints `VehicleStats` and the configured mass.

## 3. The controller reads its configuration

- [x] 3.1 In `carscript.gd`, replace the `Steering`, `Resistance` and `Braking` export groups with one `Configuration` group holding `stats: VehicleStats`; declare the nine values as plain variables with their old names and defaults, and add `_ready()` plus `apply_stats()`. No force formula, input read, drivetrain call or dashboard line changes.
- [x] 3.2 Assign the sedan in `main.tscn`: one `ext_resource` and one `stats =` line on the `Car` node, no node or value added or removed. Verify the headless editor scan is clean and the class cache contains `VehicleStats`.
- [x] 3.3 Confirm the fallback: `apply_stats()` returns with one `push_warning` when `stats` is empty, so the car keeps its defaults instead of driving at Godot's 1 kg default mass.

## 4. Measure two configurations - headless, not a playtest

- [x] 4.1 Temporary harness `tools/_measure_vehicles.tscn`: instance `main.tscn` twice, set `Car.stats` to each resource before it enters the tree, launch in 1st through `Input` (clutch in, `request_shift(1)`, clutch out), and record speed at 2 s and 4 s.
- [x] 4.2 Same harness for braking: neutral, set the body's velocity to 90 km/h along its own forward axis, hold the brake, integrate distance to rest. Both cars must start from the same speed, or the comparison measures the acceleration difference instead of the brake.
- [x] 4.3 Same harness for steering: neutral, 54 km/h along the forward axis, full right lock for 0.8 s, record peak yaw rate. Both cars must be above their `steering_full_yaw_speed`, so full lock is actually available to each.
- [x] 4.4 Record the results in `design.md` - Measurements and report any deviation rather than adjusting the numbers to match the car.
- [x] 4.5 Delete the harness (script, scene and any `.uid`) and confirm `git status` shows only the intended files.

## 5. Integration checks

- [x] 5.1 Headless editor scan: exit 0, no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines, and `VehicleStats` in `.godot/global_script_class_cache.cfg`.
- [x] 5.2 Confirm the physics is untouched: the force formulas, `_apply_drivetrain_force()` and its single `apply_central_force` call, the steering formula, the resistance and brake formulas, and every drivetrain/engine/transmission file are unchanged apart from the chassis values moving into the resource.
- [x] 5.3 Confirm no new input actions, no change to `project.godot`, and no change to `scripts/vehicle/*.gd` other than the new `vehicle_stats.gd`.

## 6. Manual playtest - needs manual playtest

The agent cannot drive the car. Report these, do not tick them on the agent's word.

1. Load `main.tscn` and drive the sedan: it must feel exactly as before - same pull, same steering, same stopping distance.
2. In the `Car` node's inspector, swap `stats` to `rancher.tres` and drive again: the car must accelerate markedly slower, brake with a longer pedal, and turn with a wider, lazier arc.
3. Change `mass` in `rancher.tres`, reload and confirm the difference grows or shrinks without touching the script.
4. Confirm the engine still idles, stalls when lugged and shifts exactly as before with each configuration.
5. Confirm the dashboard labels and the camera are unaffected.
