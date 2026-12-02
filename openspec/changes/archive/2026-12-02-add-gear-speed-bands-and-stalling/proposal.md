# Proposal

> **Superseded in part by `add-stall-braking-and-idle-creep`:** the coasting decision (D-6) and the closed-throttle release in 1st stalling are replaced by stall braking and idle creep. The ratios, the speed cap and the stall rule stand.

## Why

The six ratios added in `add-six-speed-gearbox` are geometrically even (`1.29-1.32` steps) but not matched to the speeds the car is meant to use. 2nd tops out at `63.7 km/h` against a `75 km/h` band top, 1st at `48.9` against `45`, and the top of the box is `183.3` against `230`; because `max_speed = 180` caps the car first, 5th (`141.9 km/h` at the redline) and 6th are barely usable.

Stalling does not exist at all. `CarEngine.update()` clamps the RPM target to `[idle_rpm, redline_rpm]`, so with the clutch engaged the engine can never be dragged below `900 RPM`: dumping the clutch, braking to a stop in gear or lugging a tall gear at walking pace all leave the engine idling. `drivetrain-modeling` lists stalling as the third build step, and the project's priorities put "engine RPM and stalling" right after ignition.

## What Changes

- **Gear ratios matched to the requested speed bands.** `gear_ratios` becomes `[-3.2, 0.0, 4.89, 2.93, 1.91, 1.42, 1.13, 0.96]`. Each forward gear reaches `redline_rpm` at its band maximum: `45.0, 75.1, 115.1, 154.9, 194.6, 229.1 km/h`. Steps narrow from `1.67` (1st to 2nd) to `1.18` (5th to 6th), the way a real gearbox spaces its ratios.
- **The band minimums are stall-free.** At each gear's stated minimum (`12, 25, 40, 55, 75 km/h`) the engine turns `1039, 1411, 1679, 1837, 2128 RPM`, all above `idle_rpm`, so sitting at the minimum cannot stall. Below it the new stall rule decides.
- **Stalling.** `CarEngine` gains `stall_rpm = 900`, `stall_duration = 0.25` and `throttle_support_rpm = 1500`, an `engine_stalled` signal and a `stall()` transition. While the clutch is engaged the RPM target is no longer floored at idle, so the engine can be dragged down through `stall_rpm`; once it stays below it for `stall_duration` the engine switches off, torque becomes zero, RPM decays to zero, the HUD reads `RPM: 0` and the car coasts to a stop on resistance and the pedal brake.
- **A held throttle keeps a launch alive.** The lower bound on the RPM target becomes `throttle_support_rpm * throttle` instead of `idle_rpm`, so a full-throttle clutch dump from rest holds roughly `1500 RPM` and pulls away, while a closed-throttle dump stalls. This one export tunes how forgiving launches are.
- **The speed cap stops binding under the top gears.** `max_speed` goes from `180` to `240 km/h`, above 6th's `229.1 km/h` redline, because otherwise 5th and 6th could never be used to their stated maxima. The car becomes drag-limited at about `204 km/h` in 6th, so the cap is a safety net rather than the top-speed limit.
- **Nothing else changes.** Reverse stays `-3.2`; `final_drive`, `wheel_radius`, `redline_rpm`, `idle_rpm`, `max_engine_force`, shift admission and timing, clutch rates, engine braking, rev-matching, the limiter, resistance, pedal braking, steering and the HUD layout all stay as they are.

### Not in this change

A starter motor and cranking state (restarting is still the `engine_start_stop` toggle), a torque curve, clutch slip capacity, fuel or battery, a stall warning light or any HUD change, engine-off compression braking, the `VehicleBody3D` migration, and per-scene ratio overrides.

## Capabilities

### New Capabilities

- `drivetrain/engine-stalling`: the stall condition, its grace period, the throttle support that keeps a launch alive, what a stall does to torque, RPM and the car, and how the engine is restarted.

### Modified Capabilities

- `drivetrain/gear-ratios`: the ratio set is replaced by bands whose maxima are the redline speeds `45-230 km/h`, whose minima are above idle, and whose steps narrow toward top gear; `max_speed` moves above the top gear's redline speed.

## Impact

- **`scripts/vehicle/transmission.gd` (shared script - needs team coordination).** The `gear_ratios` default and its comment change. The gear map, names, shift rules and `get_lowest_forward_driveline_ratio()` are unchanged and derive six gears from it.
- **`scripts/vehicle/engine.gd` (shared script - needs team coordination).** Adds three exports, one signal, one `stall()` transition and the stall check; the RPM target's lower bound moves from `idle_rpm` to the throttle-supported value.
- **`scripts/vehicle/drivetrain.gd` (shared script - needs team coordination).** `max_speed` default `180` -> `240` with a comment. No logic change: the stall lives in the engine, and a stopped engine already returns `0 N`.
- **`carscript.gd`, scenes and project settings.** Unchanged. It still reads one wheel force and the gear name; no new input actions and no export overrides of `gear_ratios` or `max_speed`.
- **Preserved behaviour.** Idling in neutral, rev-matching, engine braking below the redline, over-rev braking above it, the limiter, clutch bite, shift admission and timing, resistance, pedal braking, steering, camera and the dashboard's three labels.
