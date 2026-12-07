# Design

## Context

See `proposal.md` - Why for the numbers. What shapes the approach:

**Where the force is built.** `Drivetrain._calculate_wheel_force()` (`scripts/vehicle/drivetrain.gd`) is the only place torque becomes a wheel force. It reads `transmission.get_driveline_ratio()` and `get_lowest_forward_driveline_ratio()`, multiplies by `light_acceleration_force_scale` while the engine reports light acceleration, then sums `_engine_braking_force()` and `_get_creep_force()` into the signed result. `_engine_braking_force()` converts `CarEngine.get_engine_braking_torque()` through the same ratio-and-radius path.

**Why the spread hurts.** `engine_braking_torque_at_redline` and the torque behind `max_engine_force` are single figures - there is no torque curve - so the only thing that differs between gears is the ratio, and the ratios deliberately span `4.89` to `0.96`. That is fine for engine speed, which is exactly what the ratio should do; it is wrong for the force, which a real engine partly makes up for with a broader torque band.

**Constraints.** Preserve every export name and the arc of the drivetrain skill's torque chain (engine torque → clutch → ratio → wheel force); keep one export per tuning knob rather than a per-gear table; no scene edit, no new input action, no change to the single `apply_central_force`; and anything audible or felt stays a manual playtest item.

## Goals / Non-Goals

**Goals:**

- The car still builds speed in 5th and 6th, and in them reaches the light-mode ceiling in seconds rather than tens of seconds.
- Lifting off the accelerator visibly drops the needle in every gear, including top gear.
- 1st gear's feel, reverse and every other force term stay exactly as they are.
- Two exported numbers tune both complaints, so the playtest can move them without a code change.

**Non-Goals (design level):**

- No torque curve resource: the compensation is one scalar, not a per-RPM table.
- No change to gear ratios or `final_drive` - those are the gearbox spec's numbers, and the gearbox is not the thing that feels wrong.
- No change to `max_engine_force`, mass or drag: raising the global force would speed up 1st gear too, which is the one gear the user has already asked to be gentler.
- No auto-downshift or shift prompt; the player still chooses the gear.

## Decisions

### D-1 One multiplicative factor per gear, blended against 1st gear's ratio

**Decision:** `Drivetrain` gains `tall_gear_force_boost: float = 1.2` in its own `Gear Force Compensation` group and a helper:

```gdscript
func _get_tall_gear_force_factor() -> float:
    if tall_gear_force_boost <= 0.0 or transmission.is_reverse() or transmission.is_neutral():
        return 1.0

    var reference_ratio: float = transmission.get_lowest_forward_driveline_ratio()
    if is_zero_approx(reference_ratio):
        return 1.0

    var ratio_fraction: float = absf(transmission.get_driveline_ratio()) / reference_ratio

    return 1.0 + tall_gear_force_boost * clampf(1.0 - ratio_fraction, 0.0, 1.0)
```

It multiplies `drive_force` right after the light-mode scale and multiplies the brake force in `_engine_braking_force()`.

**Rationale:** The factor is `1.0` in 1st by construction (the fraction is `1.0` there), so the gear the playtest has already tuned cannot regress, and it grows smoothly toward `1 + tall_gear_force_boost` as the ratio shortens. Interpolating by the ratio rather than by gear index means an extra ratio added to `gear_ratios` lands in the right place without a table to update, and `0.0` restores the old behaviour exactly, which makes the export safe to hand to a playtest. Applying it to the engine-braking term as well is what makes lift-off work in top gear: the same ratio multiplier that starves the drive force starves the braking force, and only the compensation addresses both at once.

**Alternatives:** a per-gear boost array - more numbers to keep in step with `gear_ratios`, and nothing about the problem is per-gear; blending the *ratio* used for force toward 1st's (`lerp(driveline_ratio, reference_ratio, blend)`) - mathematically similar but nonlinear in the result, so the playtest would be guessing at a number whose effect it cannot predict; raising `max_engine_force` - scales 1st gear too, and the user has asked for 1st to be gentler; shortening the top ratios - changes the gearbox spec and the per-gear redline speeds, which are documented and were measured.

### D-2 Reverse, neutral and the other force terms are left out

**Decision:** The helper returns `1.0` in reverse and in neutral. Creep, stall braking and over-rev braking are not multiplied.

**Rationale:** Reverse's gearing (`-3.2`) is already checked against the same 68.7 km/h limit as 1st and has never been reported as slow; boosting it would change a behaviour nobody asked about and quietly rewrite a playtest item. Neutral has no transmitted force anyway, so the guard is documentation. Creep and stall braking have their own exported forces and are not engine torque at all; over-rev braking sits above the rev limit where the goal is holding the car back, and boosting it there would make an over-rev arrive as a wall.

### D-3 Engine braking torque doubles to 80 N\*m

**Decision:** `CarEngine.engine_braking_torque_at_redline` goes `40.0 → 80.0`.

**Rationale:** With the clutch engaged the needle cannot fall faster than the car slows, so the only honest lever for "revs hang when I lift" is how hard the engine drags. At 3200 RPM the old value gave 19.7 N\*m, i.e. 0.54 m/s² in 6th and 1.05 m/s² in 1st - about half of what a real engine does at that speed closed-throttle. Doubling it lands 1st gear at 1.95 m/s² (a 0.2 g engine-brake, which is what 1st gear at 3200 RPM feels like) and top gear at 1.06 m/s² with the compensation from D-1, i.e. about 108 RPM/s of needle fall instead of 55.

**Alternatives:** raise `rpm_fall_response` further - it only applies with the clutch out, so it cannot move a coupled needle at all (this is the same conclusion the `add-engine-braking-and-rpm-sync` change recorded); lower `coupled_rpm_response` - slows the needle toward the driveline, which is the wrong direction and would make the needle lag on shifts too; make the needle fall independently of road speed - unphysical while the clutch is engaged and would break the rev-match behaviour.

### D-4 The boost is applied after the light-mode scale, not instead of it

**Decision:** Order in the drive term is: unboosted force → `light_acceleration_force_scale` (if light) → `* _get_tall_gear_force_factor()`. Both are plain multipliers, so the order does not change the product; it is written this way so the mode scale keeps reading as a property of the mode and the boost as a property of the gear.

**Rationale:** Light mode's promise is that the engine holds 3200 RPM in every gear, which is enforced by the limiter cutting torque, not by the scale. Multiplying after the scale keeps that promise: the car reaches the same ceiling in 6th, only sooner. The relative gap between light and hard mode is preserved per gear, so switching modes still feels like the two modes the user accepted.

**Consequence to accept:** in light mode 6th gear is now a usable gear rather than a placeholder, so a player may stay in it and never touch the redline; hard mode remains the only way past 3200 RPM, which was already true.

## Risks / Trade-offs

- **2nd through 5th get noticeably stronger too, not just the gears that felt slow.** -> That is the point - the complaint is about the tall gears as a set, and a factor that only fired in 5th and 6th would be a cliff. The playtest can move `tall_gear_force_boost` down toward `0.6` if 2nd starts feeling like a race car.
- **More engine braking in 1st could make stop-and-go traffic abrupt.** -> 1.95 m/s² at 3200 RPM is a normal engine-brake for 1st; if it feels harsh, `engine_braking_torque_at_redline` is one export and both the rise and the fall of the needle are already documented.
- **Acceleration now outruns the numbers in older artifacts.** -> The per-gear top speeds are unchanged (they come from the ratio and the rev limit, not the force); only the time to reach them changes. `proposal.md` records which figures supersede which, and the archived changes are left as the record they are.
- **No automated check.** -> `godot` is not on `PATH` here, so the headless load cannot be run; the change is verified by reading the code, by `grep` for the export and its uses, and by hand calculation from the current exports. Whether the car now feels right is a manual playtest.
