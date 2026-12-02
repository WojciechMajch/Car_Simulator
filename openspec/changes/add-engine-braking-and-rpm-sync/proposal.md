# Proposal

## Why

Coasting in gear does nothing: at closed throttle the drivetrain force is exactly `0 N`, so lifting off only lets rolling resistance and drag slow the car (measured: `0.23 m/s²` from 68 km/h in 1st, with no drivetrain force at all). Gear changes also do not synchronise the needle with the new ratio: during a 1st-to-2nd shift at the limiter the RPM *rises* from 6459 to 6493 and then chases 2nd gear for over a second, while a 2nd-to-1st shift drops the engine to 1277 RPM at idle and climbs slowly instead of landing on 1st gear's speed.

## What Changes

- **Engine braking below the redline.** A closed-throttle drag torque on `CarEngine`, linear with engine speed and scaled by `(1 - throttle)`, gear ratio and clutch engagement, is applied as a force opposing travel. It is strongest in low gears and fades out near a standstill, so it cannot push the car backwards.
- **Shift RPM synchronisation.** From the moment a new gear is selected until the clutch is back in, engine speed targets the driveline speed of that gear and converges at a new, faster `coupled_rpm_response`, so an upshift lowers the needle and a downshift raises it through the shift and the clutch release, whether or not the throttle is held. Below idle driveline speed a launch still free-revs.
- **Tighter needle tracking while engaged.** The same coupled rate is used whenever the clutch is engaged, removing the measured ~550 RPM lag between the engine and road speed.
- The existing over-rev braking above the redline still owns the over-rev case, and peak drive force, resistance, the pedal brake, the limiter, shift rules and gear ratios are unchanged.

### Not in this change

Stalling, ignition/starter, a torque curve, clutch slip capacity, a handbrake, HUD changes, the `VehicleBody3D` migration, and any change to gear ratios or shift admission rules.

## Capabilities

### New Capabilities

- `drivetrain/engine-braking`: closed-throttle engine braking below the redline, including how it scales with engine speed and gear, when it is suppressed, and the standstill boundary.

### Modified Capabilities

- `drivetrain/engine-rpm`: adds shift-time synchronisation of engine speed to the selected gear and a faster coupled convergence rate; the existing free-rev, driveline-link and limiter requirements are unchanged.

## Impact

- **`scripts/vehicle/engine.gd` (shared script - needs team coordination).** Adds `engine_braking_torque_at_redline`, `coupled_rpm_response`, a braking-torque getter, and a `shift_sync` argument on `update()`. `engine_rpm` remains stateful and clamped as before.
- **`scripts/vehicle/drivetrain.gd` (shared script - needs team coordination).** Adds `engine_braking_epsilon` and the engine-braking term inside `_calculate_wheel_force()`, and passes the shift-sync flag. `get_wheel_force()` still returns one value signed along the forward axis.
- **`carscript.gd`.** Unchanged. It still sums one wheel force with resistance and the pedal brake in the only `apply_central_force` call.
- **Scenes and project settings.** Unchanged: no new nodes, no new input actions, no export overrides.
- **Preserved behaviour.** Drive force and `max_engine_force`, resistance, pedal braking, the rev limiter, over-rev braking, clutch bite, shift admission and timing, gear ratios and names, steering, camera and the dashboard labels.
