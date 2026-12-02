# Design

## Context

**Where the gears live.** `Transmission` (`scripts/vehicle/transmission.gd`) owns `gear_ratios: Array[float]` and `final_drive: float = 3.9`; it currently holds `[-3.2, 0.0, 4.5, 3.45, 2.65, 2.05, 1.55, 1.2]`. Nothing else stores or overrides it - `scripts/vehicle/drivetrain.tscn` only attaches the script to its `Transmission` node and `main.tscn` sets no override - so one default is the whole gearbox. The gear map, the `1`-`6` names, the highest-gear check and `get_lowest_forward_driveline_ratio()` are all derived from the array.

**Speed at the redline** is `v = redline_rpm * 2*PI*wheel_radius / 60 / (|ratio| * final_drive)`, with `wheel_radius = 0.35`, `final_drive = 3.9` and `redline_rpm = 6500`: `v_kmh = 219.91 / ratio`. Engine speed at a given road speed is `rpm = v_kmh * |ratio| * final_drive * 7.579`.

**Force per gear.** `Drivetrain._calculate_wheel_force()` normalises to the lowest forward ratio:

```gdscript
var engine_torque_equivalent := max_engine_force * wheel_radius / reference_ratio
var drive_force := engine_torque_equivalent * _throttle * driveline_ratio / wheel_radius * engagement
```

so the full-throttle wheel force in gear *n* is `max_engine_force * ratio_n / ratio_1` - `5400 N` in 1st, scaled down by the ratio in every other gear.

**How engine speed is produced.** `CarEngine.update()` (`scripts/vehicle/engine.gd`) keeps `engine_rpm` as state and moves it toward

```gdscript
var free_rev_rpm := idle_rpm + throttle * (redline_rpm - idle_rpm)
var blended_rpm := lerpf(free_rev_rpm, driveline_rpm, speed_coupling)
target_rpm = clampf(blended_rpm, idle_rpm, redline_rpm)
```

at `rpm_response` (3.0/s) free and `coupled_rpm_response` (12.0/s) while coupled. The `idle_rpm` lower clamp is why the engine can never stall today: however slow the driveline is, the target is at least `900 RPM`, and `engine_rpm` only ever converges toward it. `Drivetrain` passes `0.0` as engagement in neutral and the shift rev-match `shift_sync` during a gear change, so `speed_coupling` reaches 1.0 both by clutch engagement and by a shift.

**Constraints from the project and the skills.** Preserve export and input action names, keep the car a `RigidBody3D` with the single `apply_central_force` in `carscript.gd`, keep the engine/clutch/transmission/coordinator split, keep no magic numbers (every constant an `@export`), and keep the stall state in `CarEngine` where the RPM state lives. Feel stays a manual playtest.

**Current gearbox against the requested bands:**

| Gear | Ratio | Redline speed | Requested band | Idle in gear |
| --- | --- | --- | --- | --- |
| 1 | 4.50 | 48.9 km/h | 0-45 | 6.2 km/h |
| 2 | 3.45 | 63.7 km/h | 12-75 | 10.4 km/h |
| 3 | 2.65 | 83.0 km/h | 25-115 | 16.0 km/h |
| 4 | 2.05 | 107.3 km/h | 40-155 | 21.5 km/h |
| 5 | 1.55 | 141.9 km/h | 55-195 | 27.0 km/h |
| 6 | 1.20 | 183.3 km/h | 75-230 | 31.7 km/h |

## Goals / Non-Goals

**Goals:**

- Every forward gear reaches the redline at its band maximum, within `1 km/h`.
- Every gear's band minimum is above idle, so the minimum is a usable speed rather than a stall.
- Below idle, with the clutch engaged, the engine can be dragged down and stalls after a short grace period.
- Idling in neutral or with the clutch in never stalls, and a full-throttle launch from rest still pulls away.
- Reverse, `final_drive`, `wheel_radius`, `redline_rpm`, `idle_rpm`, `max_engine_force`, shift rules, engine braking, rev-matching, the limiter, resistance, pedal braking, steering and the HUD layout are unchanged.

**Non-Goals:**

- No starter motor or cranking state; restarting stays the `engine_start_stop` toggle.
- No torque curve, no clutch slip capacity, no fuel or battery, no stall light or other HUD change.
- No engine-off compression braking: a stalled car coasts.
- No per-scene overrides, no `VehicleBody3D` migration.

## Decisions

### D-1 Derive the ratios from the band maximums, not the minimums

**Decision:** For each band maximum `v_max`, the ratio is `219.91 / v_max`, giving `4.887, 2.932, 1.912, 1.419, 1.128, 0.956`, rounded to `4.89, 2.93, 1.91, 1.42, 1.13, 0.96`.

**Rationale:** The redline is a hard, measurable limit: at `6500 RPM` the engine is cut off, so the band maximum is exactly the speed at which the driver must shift. It therefore pins the ratio, and the band minimum follows from the ratio. Deriving from the minimums instead would put the redline wherever the ratio landed and make the maximums a matter of engine force, which the gearbox cannot control.

**Alternatives:** a geometric run from `4.89` to `0.96` (steps about `1.39`) - would put 3rd and 4th's redlines at `100` and `138 km/h`, missing both band maximums; keeping the current `1.30` run - unchanged failures; matching the minimums exactly (ratios `2.54, 1.61, 1.22, 0.98, 0.75`) - would put 1st's redline at `87 km/h`.

### D-2 Two-decimal ratios; the band minimums are drive-away guidance, not a stall boundary

**Decision:** The array is `[-3.2, 0.0, 4.89, 2.93, 1.91, 1.42, 1.13, 0.96]`. The stated minimums are met as *usable* speeds: the engine turns `1039` to `2128 RPM` at them, above idle, so nothing stalls there. The physical stall boundary is set by the stall rule in D-4, which sits below the minimums.

**Rationale:** No single ratio can hit both ends of a band unless `min / max = idle / redline = 0.138`; the requested bands run from `0.27` (2nd) to `0.39` (6th), so they describe the comfortable working range, not the mechanical limits. Two decimals keep the redline speeds inside `0.5 km/h` of the band while keeping the export readable; more decimals imply an accuracy the rest of the model (limiter band `50 RPM`, force normalisation) does not have.

**Alternatives:** fitting the minimums instead - see D-1; a separate export for the minimum speeds - would be data the drivetrain never reads.

### D-3 Raise `max_speed` to 240 km/h rather than keeping the 180 cap

**Decision:** `Drivetrain.max_speed` becomes `240.0`, above 6th's `229.1 km/h` redline speed.

**Rationale:** With `max_speed = 180` the car is stopped before 5th or 6th can reach their band maximums, so the requested bands would be unreachable and the top two gears unusable. `240` keeps the cap doing its real job - suppressing drive force above the car's design speed - while leaving the top gears free. The car does not actually reach it: full throttle in 6th gives `1060 N` against `176 N` of rolling resistance and `0.276 v²` of drag, so drive force balances at about `204 km/h` (`5790 RPM` in 6th). The cap is therefore a safety net, and top speed is drag-limited, which is the honest consequence of the force split in D-5.

**Alternatives:** leave `max_speed` at `180` - top gears stay decorative; raise `max_engine_force` so 6th reaches `229 km/h` - would need about `6900 N` (1st at `0.59 g`) and changes acceleration everywhere, outside the request; keep the cap and shorten 6th to `180 km/h` - defies the requested band.

### D-4 Stall inside `CarEngine`, with the RPM target floored by throttle support instead of idle

**Decision:** Remove the unconditional `idle_rpm` floor from the target and use `supported_rpm = throttle_support_rpm * throttle`:

```gdscript
var supported_rpm := throttle_support_rpm * clampf(throttle, 0.0, 1.0)
target_rpm = clampf(blended_rpm, supported_rpm, redline_rpm)
```

Then, while running, if `speed_coupling > 0` and `engine_rpm < stall_rpm` for `stall_duration`, call `stall()`, which sets the engine off and emits `engine_stalled`.

**Rationale:** The stall belongs where RPM is state, and the floor is the only thing making stalling impossible: an engine that is only ever pulled up toward idle can never cross the stall speed. Saying the engine's remaining support is proportional to throttle is the one modelling assumption, and it is a real one - a closed throttle supplies no torque to hold the engine against the clutch, so a dumped clutch drags it to a stop, while a held throttle does hold it. With `throttle_support_rpm = 1500`, a full-throttle launch from rest settles near `1500 RPM` and drives away, which keeps the launch behaviour the existing gearbox already has.

**Consequences to accept:** releasing the clutch at rest with little or no throttle now stalls, so a launch needs throttle - the manual playtest covers how forgiving `1500` is. A stalled engine in gear also has no engine braking (`get_engine_braking_torque()` returns `0` when not running), so the car coasts until resistance and the pedal brake stop it.

**Alternatives:** a hard RPM floor at `idle_rpm` plus a driveline test (stall when `driveline_rpm < stall_rpm`) - no visible RPM dip, and the requirement is about RPM falling below idle; a clutch torque-capacity model with RPM from torque balance - the physically right answer, but a rewrite of the RPM subsystem and out of scope; stalling only at a standstill - misses the case the request is about.

### D-5 Gate the stall on coupling, and require the grace period

**Decision:** No stall while `speed_coupling <= 0`; `stall_duration = 0.25` seconds below `stall_rpm` before the engine stops, and any reading at or above `stall_rpm` resets the timer.

**Rationale:** `speed_coupling` is `0` in neutral and at zero clutch engagement, which is exactly "the engine is free", so a free engine at idle - which settles at `900 RPM` from below - cannot be mistaken for a stall. The grace period covers the same asymmetry at the boundary: a shift rev-match, a clutch transition or the first frame of a launch can put the needle at `stall_rpm` for an instant without the engine having actually died.

**Alternatives:** stall on any frame below `stall_rpm` - flickers off on transitions; a longer, `1 s` grace - the car keeps driving in a dead gear for a second; `stall_rpm` separately tunable from idle (it is, but defaults to `900` to match the request).

### D-6 The stalled car coasts; no extra brake force

> **Superseded by `add-stall-braking-and-idle-creep`:** a stalled car now brakes to a stop, and 1st gear creeps at idle instead of stalling.

**Decision:** Nothing new slows a stalled car. Drive force is `0`, engine braking is `0`, and rolling resistance, drag and the pedal brake act as before.

**Rationale:** A stall happens when the driveline is below `900 RPM`, which is at most `31.7 km/h` in 6th and `6.2 km/h` in 1st, so the car has little speed to bleed and stops within a few tens of metres. Adding an artificial engine-off drag would be a new force path below the clutch for a case the existing resistance already handles, and the pedal brake remains the driver's tool.

**Alternatives:** engine-off compression braking in gear - realistic, but it changes `_calculate_wheel_force()`'s "no torque when not running" rule and belongs with the torque-curve change.

## Resulting gearbox

| Gear | Ratio | Driveline | Redline speed | Band | Force at full throttle | Idle in gear | RPM at band minimum | RPM after upshift at the redline |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 4.89 | 19.071 | 45.0 km/h | 0-45 | 5400 N | 6.2 km/h | 0 | - |
| 2 | 2.93 | 11.427 | 75.1 km/h | 12-75 | 3236 N | 10.4 km/h | 1039 | 3895 |
| 3 | 1.91 | 7.449 | 115.1 km/h | 25-115 | 2109 N | 16.0 km/h | 1411 | 4237 |
| 4 | 1.42 | 5.538 | 154.9 km/h | 40-155 | 1568 N | 21.5 km/h | 1679 | 4833 |
| 5 | 1.13 | 4.407 | 194.6 km/h | 55-195 | 1248 N | 27.0 km/h | 1837 | 5171 |
| 6 | 0.96 | 3.744 | 229.1 km/h | 75-230 | 1060 N | 31.7 km/h | 2128 | 5523 |
| R | -3.20 | 12.480 | 68.7 km/h | - | 5400 N | - | - | - |

Steps are `1.67, 1.53, 1.35, 1.26, 1.18`, and the band minimums all sit above idle, as D-2 requires.

## Measured (headless, temporary harness instancing `main.tscn`)

Harness: `--headless --fixed-fps 60`, instancing `main.tscn`, engine started with `toggle_engine()`, ratios and cap read back from the live nodes.

| Check | Result |
| --- | --- |
| Ratio array read at runtime | `[-3.2, 0.0, 4.89, 2.93, 1.91, 1.42, 1.13, 0.96]` |
| `get_lowest_forward_driveline_ratio()` | `19.071` |
| `max_speed` | `240.0` |
| Redline speed per gear, measured from the governing RPM `1 km/h` below each band maximum | `44.9 / 75.0 / 115.1 / 154.8 / 194.6 / 229.0 km/h` |
| Road speed at each upshift in a real acceleration run | `44.8 / 74.6 / 114.2 / 153.5 km/h`, limiter at `6472 / 6444 / 6441 / 6442 RPM` |
| Engine speed after each upshift (new gear's driveline at the shift speed) | `3877 / 4209 / 4792 / 5128 RPM` predicted; needle `3912 / 4209 / 4779 / 5102 RPM` with the clutch back in |
| Full-throttle wheel force, gears 1-6 | `5400 / 3235.6 / 2109.2 / 1568.1 / 1247.9 / 1060.1 N` |
| Neutral and reverse force | `0 N`; `-3533.7 N` |
| Each band minimum held for `2 s` with the clutch engaged | `1039 / 1411 / 1679 / 1837 / 2128 RPM`, engine running in every gear |
| Stall from `20 km/h` in 6th, no throttle | stalls after `0.28 s` at `19.8 km/h`, `0 N` force, RPM runs down to `0` |
| Coasting after that stall | `19.8` -> `18.7 km/h` over `2 s`, engine off |
| Braking stall in 3rd from `30 km/h` | stalls after `0.82 s` at `7.1 km/h` - the `0.25 s` grace after crossing `900 RPM` at about `16 km/h` |
| Full-throttle launch from rest in 1st | no stall, one frame at `892 RPM`, `44.6 km/h` after `4 s` |
| Closed-throttle clutch release at rest in 1st | stalls after `0.28 s` |
| Idle in neutral for `5 s` | `900 RPM`, running |
| Restart with the clutch in after a stall | running at `898 RPM` |
| Restart in 1st at rest with no throttle | stalls again |
| Top speed in 6th, `45 s` from `180 km/h` | `195.6 km/h` and still accelerating, `1060.1 N` drive against about `990 N` resistance, the `240` cap never binding |

- **Every band maximum is met.** The redline mapping lands within `0.1 km/h` of `45 / 75 / 115 / 155 / 195 / 230`, and the acceleration run shifted at `44.8 / 74.6 / 114.2 / 153.5 km/h`, i.e. at the limiters rather than before them. The limiter fires at `6441`-`6472 RPM`, not exactly `6500`, which is why the shift speeds sit about `0.2 km/h` under the nominal values.
- **The band minimums cannot stall.** At `12 / 25 / 40 / 55 / 75 km/h` the engine turns `1039 / 1411 / 1679 / 1837 / 2128 RPM`, and holding each for `2 s` with the clutch engaged kept the engine running. That is `139` to `1228 RPM` of headroom above `stall_rpm`.
- **Steps narrow as designed.** Landings of `3877 / 4209 / 4792 / 5128 RPM` match the `1.67 / 1.53 / 1.35 / 1.26` steps and the measured needle agrees with the new gear's driveline within `1 %`.
- **Force is the unchanged formula.** 1st measures exactly `5400 N` and every other gear `5400 * ratio / 4.89`; reverse still drives backwards at `3533.7 N` with the unchanged `-3.2`.
- **Stalling works in both directions.** A clutch dumped at `20 km/h` in 6th stalls in `0.28 s` with no torque, and braking to a stop in 3rd stalls before the car stops. The grace period is visible in the braking case: `900 RPM` is crossed at about `16 km/h`, and the stall is recorded at `7.1 km/h` a quarter of a second later.
- **Launches survive on throttle, and restarting is deliberate.** A full-throttle launch dips to `892 RPM` for a single frame - inside the grace period - and pulls to `44.6 km/h` without stalling, while a closed-throttle release at rest stalls in `0.28 s`. Restarting with the clutch in works; restarting in 1st at rest stalls again.
- **The cap no longer binds.** `240` is above 6th's `229.0 km/h` redline, and at `195.6 km/h` the car still has `1060 N` of drive against about `990 N` of resistance. The `203.9 km/h` equilibrium is approached asymptotically (each `~8 km/h` nearer it roughly doubles the time taken), which is why a 45-second run only reads `195.6`; no measured value contradicts the arithmetic.
- **Deviations:** none between the predicted redline speeds, band-minimum RPM and forces and the measured ones. Nothing about feel was measured - see the playtest list in `tasks.md`.

## Risks / Trade-offs

- **Launches need throttle now.** `throttle_support_rpm = 1500` is the single lever: too low and a keyboard launch stalls constantly, too high and stalling only happens when braking to a stop. The manual playtest judges it.
- **Wide low-gear steps.** `1.67` from 1st to 2nd drops the engine from `6500` to `3895 RPM`, so 2nd enters well below peak. That is what the requested bands imply, and it is the one place the car may feel flat.
- **Top speed is drag-limited at about `204 km/h`, not `229`.** 6th never reaches its redline speed; the band maximum remains the gear's mechanical limit. If that is judged wrong, `max_engine_force` is the lever, not the ratios.
- **`max_speed = 240` no longer stops the car.** Any future force increase now shows up as real top speed instead of being masked at `180`. That is intended, but it is a change to what the cap does.
- **The stall lives in a shared script.** `engine.gd` gains state (`_stall_timer`) and a transition; anything else that reads `is_engine_running()` sees a stall as an engine-off, which is correct but should be coordinated.
- **No automated driving test.** `godot --headless --quit` catches parse and scene errors, and the harness measures the redline speed per gear, the stall and restart behaviour and the forces; whether a stall feels right is a manual playtest.

## Migration plan

Three steps, each leaving a loadable, drivable project: change the ratios and the speed cap and confirm every gear still selects, then add the stall to `CarEngine` and confirm neutral idle and launches, then measure both together. Rollback is the `gear_ratios` line, the `max_speed` default, and the stall block in `engine.gd`.
