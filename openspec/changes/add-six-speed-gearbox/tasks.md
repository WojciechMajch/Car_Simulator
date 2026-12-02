# Tasks

Every step below leaves the project loadable and drivable. The ratio change lands in one edit, so the measurements compare the old and new gearbox directly.

Headless load check used throughout (Godot 4.7.2 is on `PATH`):
`godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` - the task passes only if the exit status is 0 and the log contains no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect and record the baseline

- [x] 1.1 Re-read `scripts/vehicle/transmission.gd` and `scripts/vehicle/drivetrain.gd`: confirm the gear map, names and `get_lowest_forward_driveline_ratio()` are derived from `gear_ratios`, and that `_calculate_wheel_force()` normalises force to the lowest forward ratio. Verify with `grep -n "gear_ratios\\|_forward_indices\\|get_lowest_forward" scripts/vehicle/*.gd`.
- [x] 1.2 Confirm nothing overrides the gearbox: `grep -n "gear_ratios\\|final_drive" scripts/vehicle/drivetrain.tscn main.tscn project.godot` returns no matches, so the export default is the whole gearbox.
- [x] 1.3 Measure the four-speed baseline with a temporary harness (`extends Node`, instanced `main.tscn`, `Input.action_press`): hold 1st gear at full throttle until the limiter, and record the speed at which it intervenes; then shift up whenever the limiter engages and record each gear's speed at the shift. Confirm 1st reaches about `68.7 km/h` and that 4th is the top gear.

## 2. Six-speed ratio set

- [x] 2.1 Replace the `gear_ratios` default in `scripts/vehicle/transmission.gd` with `[-3.2, 0.0, 4.5, 3.45, 2.65, 2.05, 1.55, 1.2]` and update the doc comment above it. Verify the headless load is clean and `grep -n "gear_ratios" scripts/vehicle/transmission.gd` shows the new array.
- [x] 2.2 Confirm the derived behaviour needs no code change: the forward indices number six, `get_gear_name()` returns `1`-`6`, `get_lowest_forward_driveline_ratio()` returns `4.5 * 3.9 = 17.55`, and an upshift request in 6th is rejected. Verify by reading `_rebuild_gear_map()` and `try_shift()` rather than by adding code.

## 3. Verification

- [x] 3.1 In the harness, hold 1st gear at full throttle from rest and record the speed when the limiter first engages: it must be at or below `50 km/h` (about `49 km/h` expected) instead of the recorded `68.7 km/h`. Measured `48.7 km/h` at `6339 RPM`.
- [x] 3.2 Run a full 1st-to-6th acceleration with an upshift each time the limiter engages, releasing and re-pressing the clutch as the shift rule requires. Record each gear's speed at the shift and the RPM after each upshift: six gears must be selected in order, each upshift must land between `4800` and `5100 RPM`, and 6th must be the last gear. Measured `4990`, `5003`, `5027`, `4917`, `5025 RPM`.
- [x] 3.3 Record the achieved top speed in 6th and confirm it is about `183 km/h` or the `max_speed` cap of `180 km/h`, i.e. unchanged from the four-speed baseline. Measured `179.5 km/h` at `6362 RPM`, capped by `max_speed`.
- [x] 3.4 Confirm the force split: full throttle in 1st still returns `+5400 N` from `get_wheel_force()`, and 6th returns about `+1440 N`. Confirm reverse still selects and drives, and that neutral still returns `0 N`. Measured `5400 N`, `1440 N`, reverse `-3840 N`, neutral `0 N`.
- [x] 3.5 Confirm the shift rule still rejects the impossible shifts: an upshift into 7th (none exists) is rejected, and selecting 1st at `60 km/h` is rejected because its driveline speed is over the redline. Measured: upshift from 6th rejected; 1st at `60 km/h` needs `7980 RPM` against a `6500` redline.

## 4. Manual playtest - needs manual playtest

The agent cannot drive the car. Report these, do not tick them on the agent's word.

1. Launch in 1st: the car must feel like it pulls properly and reaches the limiter around `50 km/h` instead of `68 km/h`.
2. Accelerate through all six gears: every shift must feel like the same size step, with no gear that feels too long or too short.
3. Cruise at `100 km/h`: pick the gear that feels natural (4th is `6059 RPM`, 5th is `4581 RPM`) and report whether 4th is too busy and 5th too tall.
4. Check top gear on the runway: the car must still reach about `180 km/h` and sit on the limiter there, as before.
5. Check the upper gears' pull: full throttle in 6th is weaker than the old 4th (`1440 N` against `2025 N`); report whether that feels acceptable or whether `max_engine_force` should rise.
6. Confirm reverse, neutral, clutch bite, stall-free idling, engine braking strength per gear, shift rev-matching, pedal braking, steering, camera and the `GEAR` label showing `1`-`6`.

## 5. Integration checks

- [x] 5.1 Run the full headless load after all edits and confirm exit status 0 with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.
- [x] 5.2 Confirm the boundaries: `grep -c "apply_central_force" carscript.gd` returns 1, `carscript.gd` is unchanged, and the only modified line in `scripts/vehicle/transmission.gd` is the `gear_ratios` default plus its comment.
- [x] 5.3 Fill in the measured section of the design with the harness results and report any deviation instead of adjusting the calculation to match the car.
- [x] 5.4 Delete the temporary harness files and confirm they are gone.

## 6. Wrap up

- [x] 6.1 Report honestly which items were verified (headless load, greps, measured redline speeds, shift RPM and top speed) and which need the playtest above, using "implemented, needs playtest" for anything about feel.
