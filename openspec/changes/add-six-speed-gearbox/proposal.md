# Proposal

> **Superseded in part:** the ratio set below was replaced by
> `add-gear-speed-bands-and-stalling` (1st `45 km/h`, 6th `229 km/h`, ratios
> `4.89 ... 0.96`, `max_speed` raised to `240`). The six-forward-gear structure,
> the derived gear map and the playtest group still apply.

## Why

The gearbox has four forward gears with `3.2, 2.1, 1.5, 1.2` and a `3.9` final drive, so 1st gear reaches the `6500` RPM redline at `68.7 km/h` on the `0.35 m` wheel - 1st is doing the job of a 2nd gear, and the steps are uneven (`1.52`, `1.40`, `1.25`) with a `105 km/h` 2nd. Six speeds with a much shorter 1st give a usable launch gear and even steps through the speed range.

## What Changes

- **Two more gears, six forward speeds.** `gear_ratios` becomes `[-3.2, 0.0, 4.5, 3.45, 2.65, 2.05, 1.55, 1.2]` (reverse, neutral, 1st-6th). Every ratio is adjusted; the steps are an even `1.29-1.32` so each upshift at the redline drops the engine to about `5000` RPM.
- **1st gear is shortened.** Its redline speed falls from `68.7` to `48.9 km/h`, so the car can no longer sit at highway speed in 1st. `2nd` tops at `63.7`, `3rd` at `83.0`, `4th` at `107.3`, `5th` at `141.9`.
- **Top speed is preserved.** 6th keeps the old top ratio of `1.2`, so the redline speed in top gear is the same `183.3 km/h` and the existing `max_speed = 180` cap still applies.
- **Reverse is unchanged** at `-3.2`, so reversing behaves exactly as before.
- **No new code paths.** `Transmission` already derives the gear map, names, lowest-gear reference ratio and shift order from `gear_ratios`, so the selectable range, the HUD's `GEAR: 1`-`GEAR: 6` labels and the refusal to shift above top gear all follow from the array. The only code edit is the export's default value.

### Not in this change

Stalling, ignition/starter, a torque curve, a change to `final_drive`, a new reverse ratio, shift admission and timing, clutch behaviour, gear ratios selected per-scene, HUD layout, and the `VehicleBody3D` migration.

## Capabilities

### New Capabilities

- `drivetrain/gear-ratios`: the six-speed ratio set, the speed each gear reaches at the redline, the even spacing between gears, the unchanged top speed and reverse ratio, and the drive force each gear produces relative to 1st.

### Modified Capabilities

None. The gear-selection and shift-admission rules in `Transmission` do not change; only the data they operate on does.

## Impact

- **`scripts/vehicle/transmission.gd` (shared script - needs team coordination).** One export default changes: `gear_ratios`. The gear map, naming, highest-gear check and `get_lowest_forward_driveline_ratio()` stay as they are and pick up six gears automatically.
- **Scenes and project settings.** Unchanged: `scripts/vehicle/drivetrain.tscn` and `main.tscn` do not override `gear_ratios`, and no input actions change.
- **Driving behaviour that changes as a result.** Acceleration is unchanged in 1st (`max_engine_force` is normalised to the lowest forward ratio, so the peak force stays `5400 N`), but full-throttle force in the upper gears is lower than before because their ratio relative to 1st is smaller: the new 4th gives `2460 N` where the old 3rd gave `2531 N`, and the new 6th gives `1440 N` where the old 4th gave `2025 N`. That is the honest consequence of a fixed engine torque and a shorter 1st.
- **Preserved behaviour.** Engine braking, shift rev-matching, over-rev braking, the rev limiter, clutch bite, pedal braking, resistance, steering, camera and the dashboard's contents all stay as they are. The gear label simply shows the derived number, so `6` appears without a HUD change.
