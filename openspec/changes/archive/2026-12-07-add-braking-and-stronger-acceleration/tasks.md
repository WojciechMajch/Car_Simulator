# Tasks

Every step below leaves the project loadable and drivable. The acceleration change is one exported value and lands first, so its measured effect is not mixed with the new brake input.

Headless load check used throughout (Godot 4.7.2 is on `PATH`):
`godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` - the task passes only if the exit status is 0 and the log contains no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect before changing anything

- [x] 1.1 Re-read `carscript.gd`, `scripts/vehicle/drivetrain.gd` and `project.godot` and record the baseline: `max_engine_force = 1800.0` (`drivetrain.gd`), the absence of any brake input, and the eight existing input actions. Verify with `grep -n "max_engine_force" scripts/vehicle/drivetrain.gd` and `grep -c "^accelerate=\|^reverse=\|^steer_left=\|^steer_right=\|^clutch=\|^shift_up=\|^shift_down=\|^engine_start_stop=" project.godot` returning 8.
- [x] 1.2 Confirm no brake input exists and record where a body force must go: `grep -c "brake" project.godot carscript.gd` returns 0, and `grep -c "apply_central_force" carscript.gd` returns 1 inside `_apply_drivetrain_force()`.

## 2. Stronger acceleration in the low gears

- [x] 2.1 Raise `max_engine_force` from `1800.0` to `5400.0` in `scripts/vehicle/drivetrain.gd` as a one-value edit, with no other change to the file or the chain. Verify the headless load is clean and `grep -n "max_engine_force: float" scripts/vehicle/drivetrain.gd` shows the new default.
- [x] 2.2 Measure the effect headlessly from rest with a temporary harness (`extends Node`, instanced `main.tscn`, `Input.action_press("accelerate", 1.0)`, stepped in `_physics_process`): 1st gear must reach about 68.3 km/h in roughly 4.5 s instead of 16.5 s, and hold it, with `force = 0 N`. Record the time and confirm the acceleration is about 4.35 m/s² at rest.
- [x] 2.3 Re-measure the per-gear top speeds in the same harness (1st, 2nd, 3rd) and confirm they are unchanged within the previous measurements (68.3 / 104.0 / 145.5 km/h), since the limiter and not the force sets them. Report any gear that now overshoots by more than ~1 km/h, because that is the limiter overshoot growing with the force.

## 3. Braking

- [x] 3.1 Add the `brake` input action to `project.godot`, bound to Space (`physical_keycode = 32`), in the existing `[input]` format. Verify the headless load is clean and that the map now has exactly nine actions with the original eight unchanged: `grep -o "^[a-z_]*={" project.godot | sort` lists `brake` plus the eight existing names, and no existing action's event line changed.
- [x] 3.2 Add the `Braking` export group with `brake_force: float = 9000.0` to `carscript.gd`, read the brake strength once per frame in `_physics_process`, and add `_calculate_brake_force(speed: float, brake_input: float) -> float` implementing the fade toward zero and the per-step momentum clamp. Pass the value through `_apply_drivetrain_force()` so the brake joins the drive, resistance and lateral-grip terms in the one `apply_central_force` call. Verify `grep -c "apply_central_force" carscript.gd` still returns 1, the headless load is clean, and the sign is correct by reading it: moving forward returns a negative forward-axis force.
- [x] 3.3 Measure braking headlessly with the same harness: from 100 km/h in 2nd with the clutch released, full brake must stop the car in about 50 m (7.5 m/s² plus drag), the speed must pass through zero exactly once, and the car must stay at 0.0 km/h for the next 2 s with the brake still held. Record the distance, the time and the final speed.

## 4. Manual playtest - needs manual playtest

The agent cannot drive the car. Report these, do not tick them on the agent's word.

1. Load `main.tscn`, start the engine, select 1st and accelerate: the car must pull noticeably harder than before - 1st gear should reach its ~68 km/h limit in a few seconds rather than ten-plus.
2. Repeat 1st to 4th: each gear must still stop climbing at its own top speed (about 69 / 105 / 147 / 180 km/h), with no runaway and no visible jitter at the limit.
3. At about 60 km/h, hold Space: the car must slow firmly and stop, without rolling backwards or juddering around zero.
4. Brake from about 100 km/h in 3rd and in 4th, and check both feel controllable rather than like a wall.
5. Roll slowly forward and press Space: the car must stop without reversing. Repeat while rolling backwards in reverse.
6. Brake in neutral, and with the clutch held: it must still slow the car.
7. Hold the accelerator and the brake together and check the behaviour is predictable (net of the two forces) rather than one key winning silently.
8. Confirm nothing else regressed: shifting, clutch bite, steering, camera and the dashboard's three labels.
9. Tune `max_engine_force` and `brake_force` in the inspector and report the values that felt right, so the defaults can be updated.

## 5. Integration checks

- [x] 5.1 Run the full headless load once more after all edits and confirm exit status 0 with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines in the log.
- [x] 5.2 Confirm the force seam and the boundaries: `grep -c "apply_central_force" carscript.gd` returns 1, `_apply_drivetrain_force()` is that call, `carscript.gd` still contains no ratio, engagement or engine-internal arithmetic, and `grep -n "brake" carscript.gd project.godot` shows only the new export, the helper, the one input read and the one action.
- [x] 5.3 Fill in the measured column of the design's sanity table with the headless results from 2.2, 2.3 and 3.3, and report any deviation instead of adjusting the calculation to match the car.

## 6. Wrap up

- [x] 6.1 Report honestly which items were verified (headless load, greps, measured acceleration and braking) and which need the playtest above, using "implemented, needs playtest" for anything about feel.
- [ ] 6.2 Update `max_engine_force` and `brake_force` to the values the playtest settled on, re-run the headless load, and confirm the measured numbers in the design still hold. Needs manual playtest: the tuning values come from the user's drive.
