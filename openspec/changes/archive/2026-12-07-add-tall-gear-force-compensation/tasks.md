# Tasks

Every step leaves the project loadable and drivable. Two exported numbers carry the change, so each one is applied in its own step and checked on its own.

Headless load check used elsewhere in this project (Godot is **not** on `PATH` in this environment, so it could not be run here):
`godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` — it passes only if the exit status is 0 and the log has no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect before changing anything

- [x] 1.1 Re-read `scripts/vehicle/drivetrain.gd` and `scripts/vehicle/engine.gd` and confirm the baseline: the drive force is `engine_torque_equivalent * _throttle * driveline_ratio / wheel_radius * engagement` with no gear-dependent term, `light_acceleration_force_scale` (0.7) is the only scale applied to it, `_engine_braking_force()` converts `get_engine_braking_torque()` through the same ratio path, and `engine_braking_torque_at_redline` is `40.0`. Verify with `grep -n "engine_torque_equivalent\|light_acceleration_force_scale\|engine_braking_torque_at_redline" scripts/vehicle/*.gd`.
- [x] 1.2 Derive the numbers the fix has to be measured against, from the exports actually in the files (1st gear driveline ratio `4.89 * 3.9 = 19.07`, `max_engine_force 5400`, `wheel_radius 0.35`, mass 1200, drag 447 N at 112.8 km/h): full-throttle force 5400 N in 1st down to 1060 N in 6th, light-mode net force in 6th at 112.8 km/h 295 N (0.25 m/s²), lift-off fall 55 RPM/s in 6th and 546 RPM/s in 1st. Record them in `proposal.md` rather than adjusting them to match the car.

## 2. Gear force compensation on the drive force

- [x] 2.1 Add `@export_group("Gear Force Compensation")` with `tall_gear_force_boost: float = 1.2` and its doc comment to `scripts/vehicle/drivetrain.gd`, plus `_get_tall_gear_force_factor()` returning `1.0` for `tall_gear_force_boost <= 0.0`, for reverse and for neutral, and `1.0 + tall_gear_force_boost * clampf(1.0 - ratio_fraction, 0.0, 1.0)` otherwise. Verify `grep -n "tall_gear_force_boost" scripts/vehicle/drivetrain.gd` shows the export and the helper, and that the helper reads `transmission.get_lowest_forward_driveline_ratio()` rather than a literal.
- [x] 2.2 Multiply `drive_force` by the factor after the `light_acceleration_force_scale` line in `_calculate_wheel_force()`. Verify with `grep -n -A2 "light_acceleration_force_scale" scripts/vehicle/drivetrain.gd` that the scale is still one line and the boost one line after it, and that no other term of the returned sum is multiplied.

## 3. Engine braking

- [x] 3.1 Multiply `brake_force` by `_get_tall_gear_force_factor()` inside `_engine_braking_force()`, before the standstill fade, so the boost scales with road speed like the rest of that term. Verify by reading the function: the fade still multiplies last and the sign is still `-signf(_forward_speed)`.
- [x] 3.2 Raise `engine_braking_torque_at_redline` from `40.0` to `80.0` on `CarEngine` and update its doc comment to say why. Verify with `grep -n "engine_braking_torque_at_redline" scripts/vehicle/engine.gd` showing the export at `80.0` and the getter unchanged.

## 4. Checks

- [x] 4.1 Recompute the per-gear force from the final exports by hand and confirm the table in `proposal.md`: 5400 / 4791 / 3651 / 2904 / 2400 / 2082 N unboosted-by-mode, `1st = 1.0` factor and `6th = 1.964`. Confirm light mode is exactly 0.7 of each.
- [x] 4.2 Confirm nothing else moved: `grep -n "apply_central_force" carscript.gd` still returns 1, `gear_ratios`, `final_drive`, `max_engine_force`, `max_speed` and `light_acceleration_force_scale` are unchanged, and `git diff --stat` touches only the two scripts plus this change's folder.
- [ ] 4.3 Run the headless load and confirm exit status 0 with no `SCRIPT ERROR`, `Parse Error` or `Invalid` in the log. **Blocked:** `godot` is not on `PATH` in this environment, so it has not been run for this change.

## 5. Manual playtest — needs manual playtest

None of these can be verified by the agent.

1. Hard acceleration, 4th, 5th and 6th: the car must now keep pulling visibly instead of feeling like it is towing something, and the needle must climb with the speedometer.
2. Light acceleration (the default), same gears: the car still stops at 3200 RPM in every gear, but reaches it much sooner in 5th and 6th than before.
3. 1st and 2nd must feel exactly as they did - if 2nd now feels like a race car, lower `tall_gear_force_boost` toward `0.6` and report the value.
4. Reverse must feel exactly as it did.
5. At about 3000 RPM in 3rd, lift off the accelerator: the car must slow noticeably and the needle must drop within a second or two, without the car feeling like the handbrake is on.
6. Same in 6th: the needle must fall instead of hanging; if it still hangs, raise `engine_braking_torque_at_redline` and report the value.
7. Release the clutch at idle in 1st in traffic speed: the stronger engine braking must not make the car lurch or stall.
8. Check nothing else regressed: idle creep still pulls away, a clutch dump still stalls, shifts still rev-match, light mode still reaches 3200 in every gear, and the dashboard labels are unchanged.
