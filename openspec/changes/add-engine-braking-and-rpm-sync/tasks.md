# Tasks

Every step below leaves the project loadable and drivable. Engine braking lands before the RPM change, so the coasting measurement is not mixed with shift behaviour.

Headless load check used throughout (Godot 4.7.2 is on `PATH`):
`godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` - the task passes only if the exit status is 0 and the log contains no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect and record the baseline

- [x] 1.1 Re-read `scripts/vehicle/engine.gd`, `scripts/vehicle/drivetrain.gd` and `carscript.gd`: confirm `_calculate_wheel_force()` returns `0.0` at closed throttle, `engine_rpm` converges at the single `rpm_response = 3.0` rate, and `get_wheel_force()` is already signed along the forward axis. Verify with `grep -n "rpm_response\|_throttle" scripts/vehicle/engine.gd scripts/vehicle/drivetrain.gd` and the headless load.
- [x] 1.2 Measure the baseline with a temporary harness (`extends Node`, instanced `main.tscn`, `Input.action_press`): coasting in 1st from about 68 km/h with the throttle released, a 1st-to-2nd upshift at the limiter, and a 2nd-to-1st downshift below 1st gear's redline speed. Record the deceleration, the `get_wheel_force()` sign, and the RPM at both ends of each shift.
- [x] 1.3 Confirm the force seam is unchanged: `grep -c "apply_central_force" carscript.gd` returns 1 and the engine braking will be part of the one wheel-force value, not a second body force.

## 2. Engine braking

- [x] 2.1 Add `engine_braking_torque_at_redline: float = 40.0` and `get_engine_braking_torque()` to `CarEngine`, returning zero when the engine is not running and scaling linearly with `engine_rpm / redline_rpm`. Verify the headless load is clean and `grep -n "engine_braking_torque" scripts/vehicle/engine.gd` shows the export and the getter.
- [x] 2.2 Add the `Engine Braking` export group with `engine_braking_epsilon: float = 0.1` and `_engine_braking_force()` to `Drivetrain`, and add its result to the signed drive term in `_calculate_wheel_force()`. The helper must use `(1 - _throttle)`, `|driveline_ratio|`, clutch engagement, a standstill fade and `-signf(_forward_speed)`. Verify the headless load is clean, `grep -c "apply_central_force" carscript.gd` still returns 1, and reading the helper shows a closed throttle returning a negative forward-axis force while the car moves forward.
- [x] 2.3 Measure coasting again in the same harness from 1st at about 68 km/h: the deceleration must be clearly above the recorded baseline, `get_wheel_force()` must be negative while the car moves forward, and the car must settle at zero without reversing. Repeat in 4th at the same road speed and confirm the braking force is smaller because the engine turns slower.
- [x] 2.4 Confirm the boundaries in the harness: full throttle produces no engine braking (the net force is still positive), coasting in neutral produces `0 N`, and holding the clutch produces `0 N`.

## 3. Shift RPM synchronisation

- [x] 3.1 Add `coupled_rpm_response: float = 12.0` to `CarEngine`, blend the convergence rate by `speed_coupling`, and take `shift_sync: bool` on `update()`. Pass `_rev_matching and not is_neutral()` from `Drivetrain`, while still passing the physical clutch engagement for governing RPM and over-rev braking. Verify the headless load is clean.
- [x] 3.2 Measure a 1st-to-2nd upshift at the limiter with the throttle held: engine speed must fall during the shift toward 2nd gear's driveline speed instead of rising toward the redline, stay within about 100 RPM of it through the clutch release instead of flaring, and hold it once engaged. Record the RPM at the shift request, at the gear change, during the clutch release and after full engagement.
- [x] 3.3 Measure a 2nd-to-1st downshift below 1st gear's redline speed: engine speed must rise toward 1st gear's driveline speed during the shift instead of settling at idle, and stay within about 100 RPM of it through the clutch release instead of dipping. Record the same samples.
- [x] 3.4 Confirm the unchanged cases headlessly: in neutral, free revving still converges at the slower `rpm_response` (about 900 to 6500 RPM over roughly a second), a launch from rest still free-revs because the driveline is at or below idle, and a stopped engine still reads 0 RPM.

## 4. Manual playtest - needs manual playtest

The agent cannot drive the car. Report these, do not tick them on the agent's word.

1. At about 60 km/h in 1st, lift off: the car must slow noticeably faster than before, with no jolt.
2. Repeat in 2nd and 4th at the same road speed: engine braking must be weaker in the higher gear.
3. Coast down to walking pace in 1st: the car must settle smoothly, with no reversal or judder around zero.
4. Shift 1st to 2nd at the redline: the needle must drop to the new gear's speed during the shift, not bounce to the redline and hang there.
5. Shift 2nd to 1st at a legal speed: the needle must rise to 1st gear's speed, without dipping to idle first.
6. Make the same two shifts with the throttle held and with it released: the direction must be the same.
7. Check partial throttle: engine braking must fade as the throttle is applied.
8. Confirm neutral and clutch-in still free-rev, and nothing else regressed: shift admission, clutch bite, pedal braking, steering, camera and the dashboard labels.
9. Tune `engine_braking_torque_at_redline` and `coupled_rpm_response` in the inspector and report the values that felt right.

## 5. Integration checks

- [x] 5.1 Run the full headless load after all edits and confirm exit status 0 with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.
- [x] 5.2 Confirm the boundaries: `grep -c "apply_central_force" carscript.gd` returns 1, `carscript.gd` is unchanged, and `grep -n "engine_braking\|shift_sync\|coupled_rpm_response\|_rev_matching" scripts/vehicle/*.gd` shows the exports, getter, helper and the one shift-sync argument.
- [x] 5.3 Fill in the measured section of the design with the harness results and report any deviation instead of adjusting the calculation to match the car.
- [x] 5.4 Delete the temporary harness files `measure_engine.gd`, `measure_engine.tscn`, `measure_edges.gd` and `measure_edges.tscn` and confirm they are gone.

## 6. Wrap up

- [x] 6.1 Report honestly which items were verified (headless load, greps, measured coasting and shifts) and which need the playtest above, using "implemented, needs playtest" for anything about feel.
- [ ] 6.2 Update `engine_braking_torque_at_redline` and `coupled_rpm_response` to the values the playtest settled on, re-run the headless load, and confirm the measured numbers in the design still hold. Needs manual playtest: the tuning values come from the user's drive.
