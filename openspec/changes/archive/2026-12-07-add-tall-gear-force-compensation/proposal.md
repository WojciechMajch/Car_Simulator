# Proposal

## Why

Playtest feedback after the acceleration modes landed: *"the RPM and the speed go up too slowly in higher gears"* and *"the rpm drops too slowly once you let go of W"*. Both come from the same place in the force chain.

`Drivetrain._calculate_wheel_force()` converts one fixed engine torque figure into wheel force by multiplying it by the selected gear's driveline ratio:

```
engine_torque_equivalent = max_engine_force * wheel_radius / reference_ratio   # 99.1 N*m
drive_force              = engine_torque_equivalent * throttle * driveline_ratio / wheel_radius * engagement
```

With `max_engine_force = 5400`, `wheel_radius = 0.35` and 1st gear's 19.07 driveline ratio, the same torque is 5400 N at the wheels in 1st and 1060 N in 6th - five times weaker, because that is exactly the ratio spread (4.89 / 0.96). A real car does not feel like that, because the engine is not a constant-torque machine and because the tall gears are only used at speed where there is little left to do; here the gearing alone decides, so 5th and 6th feel like they are towing something.

In light acceleration the same gear is also scaled by `light_acceleration_force_scale` (0.7). In 6th at 3200 RPM - 112.8 km/h - that leaves 742 N of drive against 447 N of rolling resistance and drag, a net **295 N, or 0.25 m/s²**, and it takes about 30 s to gain 5 km/h.

The lift-off complaint is the same problem seen from the other side. While the clutch is engaged `engine_rpm` follows the driveline, so the needle can only fall as fast as the car slows, and the car is slowed by `engine_braking_torque_at_redline = 40` N\*m: 19.7 N\*m at 3200 RPM, which in 6th is 210 N at the wheels against 447 N of resistance. The car sheds speed at **0.54 m/s²** and the needle at **55 RPM/s** - about half a minute from 3200 back to idle. Nothing is wrong with the RPM smoothing (`rpm_fall_response` only applies with the clutch out); the car simply has almost no engine braking in a tall gear.

## What Changes

- **Taller gears get more force.** `Drivetrain` gains `tall_gear_force_boost` (default `1.2`). The drive force and the closed-throttle engine-braking force of every forward gear are multiplied by `1 + tall_gear_force_boost * (1 - driveline_ratio / 1st_gear_driveline_ratio)`, so 1st gear is untouched, top gear gets `1 + 1.2 = 2.2x` its old force and the gears between are interpolated. The car still has a weaker, longer-legged 6th; it just no longer feels like a different car.
- **Engine braking torque is raised.** `engine_braking_torque_at_redline` goes from `40.0` to `80.0` N\*m on `CarEngine`, so lifting off the accelerator slows the car - and therefore drops the needle - at roughly twice the old rate in every gear, 1st included.
- **Nothing else in the force sum changes.** Creep, stall braking and over-rev braking keep their own terms; the acceleration modes keep their own scale; reverse, gear ratios, `final_drive`, `max_engine_force`, mass, drag and the 3200 RPM light-mode ceiling are untouched.

Full-throttle force at the wheels, clutch engaged, before → after:

| Gear | Driveline ratio | Factor | Force (N) | Light mode (N) |
| ---- | --------------- | ------ | --------- | -------------- |
| 1 | 19.07 | 1.00 | 5400 → 5400 | 3780 → 3780 |
| 2 | 11.43 | 1.48 | 3235 → 4791 | 2264 → 3354 |
| 3 | 7.45 | 1.73 | 2109 → 3651 | 1476 → 2556 |
| 4 | 5.54 | 1.85 | 1568 → 2904 | 1098 → 2033 |
| 5 | 4.41 | 1.92 | 1248 → 2400 | 873 → 1680 |
| 6 | 3.74 | 1.96 | 1060 → 2083 | 742 → 1458 |

Net force in 6th at 112.8 km/h in light mode after the change is 1458 - 447 = **1011 N (0.84 m/s²)**, and the lift-off fall in 6th at 3200 RPM is **108 RPM/s** instead of 55.

### Not in this change

Gear ratios, `final_drive`, `max_engine_force`, the car's mass, drag, rolling resistance, the light-mode 3200 RPM ceiling and its 0.7 force scale, the `rpm_fall_response` smoothing on free-revving, a torque `Curve` resource, per-gear boost values (the boost is one export, not a table), auto-downshift or shift prompts, and reverse's force, which is deliberately left exactly as the gearing makes it.

## Capabilities

### New Capabilities

- `drivetrain/gear-force-compensation`: how the force of a taller forward gear is blended back toward 1st gear's force, which terms of the force sum it applies to, and how much engine braking the driveline drags with when the throttle is closed.

### Modified Capabilities

None. `openspec/specs/` holds no engine-braking capability to modify - `drivetrain/engine-braking` lives only in the unarchived `add-engine-braking-and-rpm-sync` change - so the raised torque default is specified here as part of the new capability, and that change's `40.0` is recorded as superseded rather than edited.

## Impact

- **`scripts/vehicle/drivetrain.gd` (shared script - needs team coordination).** One new export group `Gear Force Compensation` with `tall_gear_force_boost`, one helper `_get_tall_gear_force_factor()`, one multiply on the drive force and one on the engine-braking force. No signature, signal or existing export changes.
- **`scripts/vehicle/engine.gd` (shared script - needs team coordination).** One default value changes, `engine_braking_torque_at_redline: 40.0 → 80.0`, with the doc comment updated. No formula, signal or export name changes.
- **Scenes and project settings.** Untouched. `main.tscn`, `drivetrain.tscn`, `project.godot` and the input actions are unchanged, and the new export is read from the script default because nothing overrides it.
- **Preserved behaviour.** Ignition, stalling, clutch bite, shift rules and rev-matching, idle creep, stall braking, over-rev braking, the light-mode ceiling reachable in every gear, resistance, the single `apply_central_force`, steering, camera, dashboard labels and all audio.
- **Verification limit.** `godot` is not on `PATH` in this environment, so the headless load has not been run for this change; the numbers above are hand calculations from the exports, and everything about feel needs a manual playtest.
