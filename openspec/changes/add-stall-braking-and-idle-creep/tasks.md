# Tasks

Every step below leaves the project loadable and drivable.

Headless load check used throughout (Godot 4.7.2 is on `PATH`):
`godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` - the task passes only if the exit status is 0 and the log contains no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect the current drivetrain

- [x] 1.1 Re-read `scripts/vehicle/engine.gd`, `scripts/vehicle/drivetrain.gd`, `scripts/vehicle/transmission.gd` and `scripts/vehicle/clutch.gd`: confirmed a stall switches the engine off with no state left behind, `_calculate_wheel_force()` returns `0 N` for a non-running engine, and `Transmission` has no "first gear" query yet.
- [x] 1.2 Confirmed the RPM coupling: `CarEngine.update()` blends toward driveline speed by engagement and floors the target at `throttle_support_rpm * throttle`, which is why a closed-throttle release at rest in 1st stalls, and why creep needs a driveline-speed floor.
- [x] 1.3 Confirmed `carscript.gd` only reads `get_wheel_force()` and the HUD getters, and that nothing else reads `is_engine_running()`, so a stall/off distinction can stay inside `engine.gd`.

## 2. Stall braking

- [x] 2.1 Added `_stalled` to `CarEngine`, set it in `stall()`, cleared it in `set_running(true)`, and exposed `is_stalled()`.
- [x] 2.2 Added the `Stall Braking` export group (`stall_braking_force = 12000.0`, `stall_braking_epsilon = 0.5`) and returned the stall braking force from `_calculate_wheel_force()` when `engine.is_stalled()`, scaled by clutch engagement and faded near a standstill.
- [x] 2.3 Added `is_stalled()` to `Drivetrain` and confirmed a key-off engine still returns `0 N` from the same method.

## 3. Idle creep

- [x] 3.1 Added `Transmission.is_first_gear()`, derived from the forward gear map.
- [x] 3.2 Added the `Idle Creep` export group (`creep_speed = 8.0` km/h, `creep_force = 2500.0` N, `creep_fade_band = 0.7` km/h, `creep_max_throttle = 0.05`) and the creep force term in `_calculate_wheel_force()`.
- [x] 3.3 Added the creep driveline-speed floor in `Drivetrain.update()`, so the engine turns at the creep speed's driveline speed instead of being dragged to a stop.
- [x] 3.4 Confirmed a full-throttle launch is unchanged: `_throttle` above `creep_max_throttle` disables creep, so 1st gear still measures `5400 N`.

## 4. Verification (headless harness instancing `main.tscn`)

- [x] 4.1 Creep from rest: engine running, 1st gear, no throttle, clutch released - measured `5.91 km/h` at `1 s` and a steady `7.84 km/h` from `2 s` to `8 s` at `1156 RPM`, engine running throughout.
- [x] 4.2 Creep under the brake: held the brake from creep speed (`7.84 km/h` to `0.12 km/h` in `2 s`, engine still running), then released it and the car crept back to `7.84 km/h`.
- [x] 4.3 Launch force: full throttle in 1st from rest measured `5400.0 N` and `44.7 km/h` after `3 s`, so creep adds nothing.
- [x] 4.4 Stall braking: stalled 6th at `20 km/h` after `0.27 s` at `19.22 km/h` and reached a standstill `0.61 s` later; speed then read `0.000 km/h` with no backwards motion over the next `3 s`.
- [x] 4.5 Braking stall: stalled 3rd from `30 km/h` after `0.83 s` at `6.06 km/h`, and was stopped at `3.02 s` with the engine off.
- [x] 4.6 Key-off: stopped the engine with `set_running(false)` while rolling at `30 km/h` in 3rd; after `2 s` the car read `28.83 km/h`, `is_stalled()` false and `0 N` - it coasts.
- [x] 4.7 2nd gear at rest with closed throttle showed `0 N`, no creep and stalled (`stalled true`, RPM `0`); reverse at rest behaved the same, with no creep force.
- [x] 4.8 Restart: after a stall, `set_running(true)` cleared `is_stalled()` and the wheel force returned to `0 N`.
- [x] 4.9 Filled in the measured section of the design with the harness results.

## 5. Manual playtest - needs manual playtest

The agent cannot drive the car. Report these, do not tick them on the agent's word.

1. Start in 1st, leave the throttle alone and release the clutch: does the car creep away smoothly at about `8 km/h`, and does the engine sound/read sensibly (`~1150 RPM`)?
2. Stall the car (brake to a stop in 3rd, or lug 4th) and confirm it sheds speed quickly and stops, without lurching backwards or looking like a handbrake.
3. Sit at a standstill in 1st with the clutch out and hold the foot brake: does the car stay put, and does releasing the brake creep it forward again?
4. Check that switching the engine off with the key at speed still coasts as before, rather than braking like a stall.
5. Confirm a normal launch (W plus clutch) still feels the same, and that reverse, neutral, shifts and the other five gears are unaffected.
