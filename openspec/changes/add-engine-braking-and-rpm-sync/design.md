# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Current engine model.** `CarEngine.update()` keeps `engine_rpm` as state and moves it toward a target at `rpm_response * delta` (3.0/s, about a 0.33 s time constant). The target is `lerpf(free_rev_rpm, driveline_rpm, engagement)`, clamped to `[idle_rpm, redline_rpm]`, where `free_rev_rpm = idle_rpm + throttle * (redline_rpm - idle_rpm)` (`scripts/vehicle/engine.gd`).

**Current force model.** `Drivetrain._calculate_wheel_force()` returns `0.0` whenever the throttle is closed, because the drive force is proportional to `_throttle`. Its only negative case is over-rev braking above `redline_rpm`. The value is already signed along the vehicle's forward axis and is summed with resistance and the pedal brake in `carscript.gd`'s single `apply_central_force` call.

**Measured baseline** (headless, temporary harness instancing `main.tscn`, 60 Hz, same run for all three observations):

- **Coasting:** 1st gear at 68.35 km/h, throttle released. Over 3.98 s the car falls to 65.11 km/h, i.e. **0.23 m/s²**, and `get_wheel_force()` is **`0 N`** for the whole segment. Only drag and rolling resistance slow the car.
- **Upshift 1 to 2 at the limiter with the throttle held:** RPM **rises from 6459 to 6493** during the clutch-out window (13.40-14.10 s) and gear 2 is selected at 13.85 s. After the clutch re-engages it falls to 5020 RPM at 14.60 s, still about 600 RPM above 2nd gear's driveline speed.
- **Downshift 2 to 1 at 48.9 km/h:** the clutch is pressed at 16.80 s, the shift is accepted at 17.20 s, and RPM has already fallen from 3150 to **1850**. In 1st gear it climbs from 1850 to 3993 RPM by 18.20 s, still about 550 RPM below the driveline speed.

**Constraints from the request and the project.** Preserve export and input action names. Keep the car a `RigidBody3D` and keep the force in the single function. No other driving behaviour changes.

## Goals / Non-Goals

**Goals:**

- Lifting off in gear slows the car through the engine, not only through drag, and the effect scales with engine speed and gear.
- A gear change moves engine speed toward the new ratio's speed in the correct direction, during the shift, with or without throttle.
- The needle tracks road speed closely while the clutch is engaged.

**Non-Goals (design level):**

- No torque curve: drag torque is one linear coefficient, like the drive force.
- No stalling, no idle-control model, no fuel cut on over-run: engine braking is a resistance term.
- No change to the over-rev brake, the limiter, shift admission, clutch bite or the pedal brake.
- No HUD change: the existing RPM label shows the result.

## Decisions

### D-1 Engine drag torque lives on `CarEngine`, the wheel force on `Drivetrain`

**Decision:** `CarEngine` gains

```gdscript
## Closed-throttle drag torque at redline, in N*m. Scales linearly with speed.
@export var engine_braking_torque_at_redline: float = 40.0

func get_engine_braking_torque() -> float:
    if not engine_running:
        return 0.0
    return engine_braking_torque_at_redline * clampf(engine_rpm / redline_rpm, 0.0, 1.0)
```

`Drivetrain` turns it into force in `_engine_braking_force()` and adds it to the drive term inside `_calculate_wheel_force()`.

**Rationale:** Drag torque is a property of the engine (it depends on its speed), while the gear ratio, wheel radius and clutch are the drivetrain's to apply. This mirrors the existing split for over-rev braking, so both negative torques follow one path. Putting the whole force in `carscript.gd` would duplicate the gear chain and give the body script engine knowledge it does not have.

**Alternatives:** engine braking directly in `carscript.gd` - wrong layer, needs ratio and torque; a negative drive force (`throttle - engine_braking_fraction`) - cannot express both partial throttle and drag at once, and would make the drive force non-linear in throttle without a table.

### D-2 The braking force is closed-throttle drag, scaled by gear, clutch and speed

**Decision:** In `Drivetrain`:

```gdscript
@export_group("Engine Braking")
## Below this speed engine braking fades out, so it cannot reverse the car.
@export var engine_braking_epsilon: float = 0.1

func _engine_braking_force() -> float:
    var closed_throttle := 1.0 - clampf(_throttle, 0.0, 1.0)
    if closed_throttle <= 0.0:
        return 0.0
    var drag_torque := engine.get_engine_braking_torque() * closed_throttle
    var driveline_ratio := absf(transmission.get_driveline_ratio())
    var brake_force := drag_torque * driveline_ratio / wheel_radius * clutch.get_engagement()
    var fade := clampf(absf(_forward_speed) / engine_braking_epsilon, 0.0, 1.0)
    return -signf(_forward_speed) * brake_force * fade
```

It is added to the signed drive term: `signf(ratio) * drive_force + _engine_braking_force()`.

**Rationale:** Closed-throttle drag in a real engine rises with speed and is transmitted through the same ratio and clutch as drive. The sign convention matches over-rev braking (oppose travel, not the gear direction), so reverse and a car rolling backwards in a forward gear both brake correctly with no special case. The fade is the same boundary rule as rolling resistance and the pedal brake: without it the force at a standstill would be non-zero and could push the car backwards. `engine_braking_epsilon` is a separate export because the drivetrain does not own the body's `rolling_epsilon`.

**Numbers** at 40 N*m and 1200 kg, before drag and rolling:

| Engine speed | Drag torque | 1st (12.48) | 2nd (8.19) | 3rd (5.85) | 4th (4.68) |
| --- | --- | --- | --- | --- | --- |
| 900 rpm (idle) | 5.5 N*m | 197 N (0.16 m/s²) | 130 N | 93 N | 74 N |
| 3000 rpm | 18.5 N*m | 659 N (0.55 m/s²) | 432 N | 309 N | 247 N |
| 6500 rpm (redline) | 40.0 N*m | 1426 N (1.19 m/s²) | 936 N | 669 N | 535 N |

At 60 km/h in 1st (about 5675 rpm) the force is about 1244 N, i.e. 1.04 m/s² plus 0.16 m/s² of drag, against the measured 0.23 m/s² today. In 4th at the same road speed the engine turns only about 2600 rpm, so the braking force is about 225 N - weak, as it should be in a tall gear.

### D-3 A shift rev-matches the selected gear until the clutch is back in

**Decision:** `CarEngine.update()` takes `shift_sync: bool`. From the accepted shift until the clutch is fully engaged, the speed coupling used for the target and the convergence rate is forced to `1.0`:

```gdscript
var speed_coupling := 1.0 if shift_sync else clampf(engagement, 0.0, 1.0)
var blended_rpm := lerpf(free_rev_rpm, driveline_rpm, speed_coupling)
var response_rate := lerpf(rpm_response, coupled_rpm_response, speed_coupling)
```

`Drivetrain` sets a `_rev_matching` latch when a shift is accepted and clears it when the clutch is fully engaged or the selected gear's driveline speed falls to `idle_rpm` or below, which is a launch from rest where the clutch must slip and the engine must be free to rev. `shift_sync` is then `_rev_matching and not is_neutral()`. The physical `engagement` is still passed separately for governing RPM and over-rev braking, and force remains zero during the shift.

**Rationale:** The player cannot blip the throttle on a downshift, so without help the needle falls to idle while the clutch is out and then has to be dragged up by the clutch. The measured baseline shows exactly that (3150 to 1850 RPM during the clutch press). Targeting the new gear's speed produces the requested direction in both cases: 6490 to about 4265 RPM on the 1st-to-2nd shift, and 1850 to about 4560 RPM on the 2nd-to-1st shift. Doing it through the existing target-and-converge path keeps engine speed stateful, so the needle moves continuously instead of jumping.

The latch covers the clutch release too, because the existing blend target is mostly free-rev at low engagement: measured with only the shift window covered, the needle landed at 4316 RPM and then flared back to 5093 as the clutch bit with the throttle held, and it would dip below the driveline with the throttle closed. Holding the match until engagement reaches `1.0` keeps the needle on the new gear's speed. The idle-driveline exception keeps a launch from being pinned to idle, which would break the existing intermediate-engagement blend.

**Alternatives:** cutting throttle during the shift - lowers RPM on an upshift but also dips it toward idle on a downshift, which is the opposite of what is wanted, and it silently ignores a held throttle; assigning `engine_rpm = driveline_rpm` - instantaneous, visibly a jump, and it discards the state model; coupling the engine to the driveline whenever the clutch is out - destroys free revving in gear; covering only the shift timer - the measured flare and dip during clutch release described above.

### D-4 Coupled convergence is faster than free revving

**Decision:** `CarEngine` gains `coupled_rpm_response: float = 12.0` (1/s). The response rate is `lerpf(rpm_response, coupled_rpm_response, speed_coupling)`. With the clutch engaged, or during a shift, engine speed converges with an ~0.083 s time constant; free revving keeps `rpm_response = 3.0`.

**Rationale:** With the clutch locked, the engine cannot physically lag the wheels by hundreds of RPM - the car's inertia dominates. The measured baseline shows ~600 RPM of lag while accelerating in 2nd and ~550 RPM after the downshift, which is an artifact of applying the free-rev rate to a coupled state. A 12/s rate covers 96.5% of the gap in a 0.25 s shift (`1 - (1 - 12/60)^15`), so the new gear's speed is reached within the shift window.

**Alternatives:** one global faster rate - would make free revving snap and lose the deliberate `rpm_response` character; no rate change - the rev-match would only complete about 55% within the shift, leaving the same visible lag.

## Measured (headless, temporary harnesses instancing `main.tscn`)

| Check | Before | After |
| --- | --- | --- |
| 1st-gear coast from 68.35 km/h over 3.98 s | 65.11 km/h, 0.23 m/s², `0 N` | 51.26 km/h, 1.19 m/s², `-1415 N` at the limiter falling to `-1071 N` |
| 4th-gear coast from 60.08 km/h over 4.0 s | not measured | 55.10 km/h, 0.35 m/s², `-172 N` |
| 1-to-2 upshift at the limiter, throttle held | 6459 -> 6493 RPM during the shift, 5020 RPM 0.5 s after re-engagement | 6488 -> 4265 RPM by the end of the shift, 4226 RPM at 14.25 s, then 2nd gear's driveline |
| 2-to-1 downshift at 46 km/h | 3150 -> 1277 RPM (idle) after 1st was selected, 3993 RPM 0.65 s later | 1546 RPM when 1st was selected, 2543 -> 4325 RPM during the shift, 4338 RPM against a 4331 RPM driveline |
| Clutch held / neutral coast in 4th | `0 N` (no engine braking existed) | `0 N`, as intended |
| Full throttle in 1st / 4th | drive force | `+5400 N` / `+2025 N`, with no braking term |
| In-gear stop in 4th with the throttle closed | not measurable | 1.46 -> 0.64 m/s over 3.5 s, never negative |
| Launch from rest, half clutch | free-revved | free-revved to 5024 RPM, then pulled to 3662 RPM by the half-engaged clutch |

- **Engine braking matches the calculation.** 40 N*m * 12.48 / 0.35 * 6465/6500 = 1418 N measured `-1415 N` in 1st at the limiter; 40 * 4.68 / 0.35 * 0.325 = 174 N measured `-172 N` in 4th at 60 km/h. The 1st-gear coast deceleration is 1.19 m/s² against the 0.23 m/s² measured before, and the car never reverses in gear.
- **The upshift now lands on the new ratio.** 4265 RPM at the end of the shift against a 4233 RPM target, within 40 RPM through the clutch release, and 4448 against a 4498 RPM driveline at 14.70 s while still accelerating (the residual lag is the coupled time constant).
- **The downshift's remaining dip is before the gear change, not after it.** 1546 RPM at acceptance versus 1277 RPM in the baseline, which fell further because 1st had already been selected. Once 1st is selected the needle rises monotonically to 4338 RPM against a 4331 RPM driveline.
- **The clutch re-engagement flare is gone.** With only the shift timer covered, the same harness measured 4316 RPM at the end of the shift and a 5093 RPM flare as the clutch bit; holding the match until engagement removes it.

## Risks / Trade-offs

- **Engine braking may feel too strong in 1st.** 1.19 m/s² at the redline is close to the 1.35 m/s² of drive at the old force. -> `engine_braking_torque_at_redline` is an export; the playtest tunes it.
- **A rev-match is an automatic action the driver did not request.** -> It only acts inside the 0.25 s shift window, always toward the selected gear's speed, and it is the behaviour the request asks for; it is also what modern rev-matching gearboxes do.
- **The faster coupled rate may make the needle twitchy on a bumpy frame.** -> The rate is an export; 12/s is still smoothed over several frames, and the measured curve is reported below.
- **Engine braking and the pedal brake add up.** -> Both are exports and independent; the sum is the honest result and matches how the other resistance terms already combine.
- **After a shift, holding the clutch in keeps the engine matched to road speed.** -> The latch clears when the clutch is fully released or the driveline falls to idle; pressing the clutch after normal driving (with no shift) still free-revs.
- **The idle floor still means very low road speed shows idle RPM.** -> Unchanged by this change; the standstill fade keeps the braking force at zero there.
- **No automated driving test.** -> `godot --headless --quit` catches parse and scene errors, and the harness measures coasting deceleration and RPM at both ends of a shift; feel stays a manual playtest.

## Migration plan

Three steps, each leaving a loadable, drivable project: add the engine drag getter (unused, behaviour-neutral), apply it in the drivetrain and measure coasting, then add the coupled rate and shift synchronisation and measure both shifts. Rollback is one file each for the engine and the drivetrain.
