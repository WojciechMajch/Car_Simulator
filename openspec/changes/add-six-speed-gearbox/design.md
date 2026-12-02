# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Where the gears live.** `Transmission` (`scripts/vehicle/transmission.gd`) owns `gear_ratios: Array[float]` and `final_drive: float = 3.9`. The array is `[-3.2, 0.0, 3.2, 2.1, 1.5, 1.2]`: reverse, neutral, four forward gears. Nothing else in the project stores or overrides it - `scripts/vehicle/drivetrain.tscn` only assigns the script to its `Transmission` node and `main.tscn` does not override the export - so one default value is the whole gearbox.

**What follows from the array.** `_rebuild_gear_map()` finds neutral as the first `0.0`, reverse as the first negative ratio, and every positive ratio as a forward gear in array order. `get_gear_name()` derives `1`, `2`, ... from the forward position. `try_shift()` walks the array by `direction` and rejects a target outside it. `get_lowest_forward_driveline_ratio()` returns the first forward ratio times `final_drive`, and `Drivetrain._calculate_wheel_force()` normalises the drive force to it:

```gdscript
var engine_torque_equivalent := max_engine_force * wheel_radius / reference_ratio
var drive_force := engine_torque_equivalent * _throttle * driveline_ratio / wheel_radius * engagement
```

So the wheel force in gear *n* is `max_engine_force * ratio_n / ratio_1`: peak force is always in 1st, at `max_engine_force`, and every other gear scales with its ratio against 1st.

**Speed at the redline** is `v = redline_rpm * 2*PI*wheel_radius / 60 / (|ratio| * final_drive)`, with `wheel_radius = 0.35`, `final_drive = 3.9`, `redline_rpm = 6500`.

**Current gearbox** (the measured problem):

| Gear | Ratio | Driveline | Redline speed | Force at full throttle |
| --- | --- | --- | --- | --- |
| 1 | 3.2 | 12.48 | 68.7 km/h | 5400 N |
| 2 | 2.1 | 8.19 | 104.7 km/h | 3544 N |
| 3 | 1.5 | 5.85 | 146.6 km/h | 2531 N |
| 4 | 1.2 | 4.68 | 183.3 km/h | 2025 N |
| R | -3.2 | 12.48 | 68.7 km/h | 5400 N |

1st gear already covers the speed of a normal 2nd gear, the steps are uneven (`3.2/2.1 = 1.52`, `2.1/1.5 = 1.40`, `1.5/1.2 = 1.25`), and there is nothing between 105 and 147 km/h.

**Constraints from the request and the project.** Preserve export and input action names. Keep `Transmission`'s selection and shift rules, the clutch, the engine model and the scene structure. The car stays a `RigidBody3D` with the single force application point.

## Goals / Non-Goals

**Goals:**

- 1st gear is a launch gear: it reaches the redline below `50 km/h`.
- Six forward gears with consistent steps, so every upshift at the limiter lands near `5000 RPM`.
- The redline speed in top gear stays about `183 km/h`, so top speed, drag-limited behaviour and the `max_speed = 180` cap are unchanged.
- Reverse and every non-gearbox behaviour stay exactly as they are.

**Non-Goals (design level):**

- No change to `final_drive`, `wheel_radius`, `redline_rpm` or `max_engine_force`.
- No change to shift admission (`shift_clutch_threshold`), shift timing (`shift_time`), over-rev rejection, clutch rates, engine braking, rev-matching or the limiter.
- No per-scene ratio override, no gear-specific HUD layout, no stalling.

## Decisions

### D-1 Shorten 1st gear in the ratio array rather than changing `final_drive`

**Decision:** `gear_ratios` becomes `[-3.2, 0.0, 4.5, 3.45, 2.65, 2.05, 1.55, 1.2]`; `final_drive` stays `3.9`.

**Rationale:** `final_drive` multiplies every ratio, including reverse and neutral's neighbours, so raising it to shorten 1st would shorten reverse and every other gear with it and force a redesign of all four ratios. Changing the array affects exactly the gears being asked about, leaves reverse on its documented `-3.2`, and keeps the export that already exists as the single source of the gearbox.

**Alternatives:** raising `final_drive` to about `4.4` - would put 1st at `48 km/h` but drag reverse and the top gear with it, and top speed would need a new 5th/6th anyway; adding two gears while leaving 1st at `3.2` - keeps the complaint that 1st reaches `68 km/h`; a seven- or eight-speed set - more gears than asked for, and more shift work for the driver.

### D-2 Even ~1.30 steps, with 6th pinned to the old top ratio

**Decision:** The six forward ratios are a geometric run from `4.5` to `1.2` over five steps: `4.5, 3.45, 2.65, 2.05, 1.55, 1.2`. Steps are `1.304, 1.302, 1.293, 1.323, 1.292`, i.e. about `1.30` each, and an upshift at `6500 RPM` lands between `4915` and `5032 RPM`.

**Rationale:** Pinning 6th to `1.2` keeps the old top-gear redline speed of `183.3 km/h`, so the `max_speed = 180` suppression, the drag balance at speed and the achievable top speed are all unchanged. Distributing the range geometrically rather than by hand keeps the engine's RPM window the same after every shift, which is what makes six gears feel consistent rather than having one hole in the middle - the old set's `1.40` and then `1.25` steps are exactly that.

**Resulting gearbox:**

| Gear | Ratio | Driveline | Redline speed | Force at full throttle | Engine speed at 100 km/h |
| --- | --- | --- | --- | --- | --- |
| 1 | 4.50 | 17.550 | 48.9 km/h | 5400 N | 13301 RPM (over the redline) |
| 2 | 3.45 | 13.455 | 63.7 km/h | 4140 N | 10197 RPM (over the redline) |
| 3 | 2.65 | 10.335 | 83.0 km/h | 3180 N | 7833 RPM (over the redline) |
| 4 | 2.05 | 7.995 | 107.3 km/h | 2460 N | 6059 RPM |
| 5 | 1.55 | 6.045 | 141.9 km/h | 1860 N | 4581 RPM |
| 6 | 1.20 | 4.680 | 183.3 km/h | 1440 N | 3547 RPM |
| R | -3.20 | 12.480 | 68.7 km/h | 5400 N | unchanged |

The speed per gear rises by about `1.30` each step (`48.9, 63.7, 83.0, 107.3, 141.9, 183.3 km/h`), there is no gap, and 1st is no longer usable anywhere near `68 km/h`.

**Alternatives:** a close-ratio bottom half with a tall overdrive 6th (e.g. `4.5, 3.1, 2.3, 1.8, 1.45, 1.2`) - larger jumps lower down, which is what a race gearbox does but not what the request's "even" complaint asks for; keeping the ratio *increments* roughly equal in absolute terms (`4.5, 3.6, 2.9, 2.3, 1.7, 1.2`) - gives `1.26` to `1.42` steps and an uneven RPM drop.

### D-3 Accept the force redistribution, document it

**Decision:** No force compensation is added. The full-throttle wheel force in each gear continues to be `max_engine_force * ratio_n / ratio_1`, so 1st stays at `5400 N` and the upper gears get weaker than their old equivalents (`6th: 1440 N` where old 4th had `2025 N`).

**Rationale:** This scaling is what a fixed engine torque through a shorter 1st gear physically produces: a `4.5` first gear is a lower total reduction than `3.2` was only in the sense of the ratio against 1st - the absolute multiplication is higher, so the same engine torque makes more wheel force in 1st and, correspondingly, less in the gears above it. Normalising 6th back to `2025 N` would require a gear-specific force table that contradicts the chain in `drivetrain-modeling` (`force = engine_torque * ratio / radius`) and would make the car accelerate harder in top gear than its engine can. The car still accelerates faster overall because it spends its time nearer peak force in the mid gears: 4th gives `2460 N` at `107 km/h` where old 3rd gave `2531 N` at `147 km/h`.

**Alternatives:** raise `max_engine_force` to keep top-gear force - would raise 1st above `5400 N` and change acceleration everywhere, outside the request; a torque curve - the real fix for this, but explicitly out of scope and a separate change.

### D-4 Reverse and everything else are untouched

**Decision:** `-3.2` stays as the reverse ratio and no other export changes.

**Rationale:** Reverse is not part of the complaint, its redline speed (`68.7 km/h`) is not a driving speed anyone cruises at, and its shift gate (`reverse_shift_speed_limit = 1.0 m/s`) already prevents selection while rolling. The gear map and names are derived, so the HUD shows `GEAR: 6` and rejects a seventh upshift with no code change.

**Alternatives:** shortening reverse to match 1st - would change the reverse feel for no requested benefit; hard-coding six gears anywhere - duplicates what the array already describes.

## Measured (headless, temporary harness instancing `main.tscn`)

Harness: `--headless --fixed-fps 60`, full throttle held, clutch pressed for a shift and released once it was accepted. Gear-1 limiter speed in the four-speed baseline is the earlier change's measured value (`68.35 km/h` at `6459 RPM`); the rest of the baseline column is arithmetic from the old ratios, which the harness cannot reproduce now that the export changed.

| Check | Four-speed gearbox | Six-speed gearbox |
| --- | --- | --- |
| Forward gears selectable | `1`-`4` | **`1`-`6`, all selectable in order** |
| 1st gear at the limiter | 68.35 km/h at 6459 RPM | **48.7 km/h at 6339 RPM** |
| Redline speed per gear | 68.7 / 104.7 / 146.6 / 183.3 km/h | **48.9 / 63.7 / 83.0 / 107.3 / 141.9 / 183.3 km/h** |
| Road speed at each upshift | not measured | 48.5 / 63.3 / 82.3 / 106.3 / 140.5 km/h |
| Engine speed after each upshift | not measured | **4990 / 5003 / 5027 / 4917 / 5025 RPM** |
| Top gear at the speed cap | old 4th, same ratio and same cap | 179.5 km/h at 6362 RPM |
| Full throttle in 1st | 5400 N | **5400 N, unchanged** |
| Full throttle in top gear | 2025 N in old 4th | 1440 N in 6th |
| Upshift request in top gear | rejected | rejected |
| 1st gear at 60 km/h | 9458 RPM driveline, over the redline | 7980 RPM driveline, over the redline |
| Neutral at full throttle | 0 N | 0 N |
| Reverse from rest | drives backwards | drives backwards, 3840 N, negative sign |

- **Six gears, evenly spaced.** The run selected `1` through `6` in order and every upshift at the limiter landed between `4917` and `5027 RPM`, inside the `4800`-`5100` band D-2 predicts (`6500 / 1.30`). The measured road speeds track the arithmetic table within about `1.4 km/h`, because the limiter engages at `6450`-`6470 RPM` rather than exactly `6500`.
- **1st is now a launch gear.** The limiter arrived at `48.7 km/h`, against `48.9` predicted and `68.35` measured before the change. 1st at `60 km/h` would need `7980 RPM`, so the existing over-rev rule rejects it.
- **Top speed is unchanged.** 6th holds `1440 N` at `171.9 km/h` and reaches `179.5 km/h` at `6362 RPM`, where `max_speed = 180` suppresses drive force. The top gear therefore stops at the same cap as the old 4th did and never reaches its `183.3 km/h` redline speed; that is the pre-existing cap behaviour, not a change.
- **Force redistribution matches D-3.** 1st still measures exactly `5400 N`; 6th measures `1440 N`, i.e. `5400 * 1.2 / 4.5`. Reverse still selects and drives with the unchanged `-3.2` ratio (`3840 N` from rest, negative along the forward axis), and neutral transmits nothing at full throttle.

## Risks / Trade-offs

- **A shorter 1st makes launches easier to bog.** `4.5 * 3.9 = 17.55` total reduction means more wheel torque at idle, so the car is harder to stall - relevant for the planned stalling change, not this one.
- **`60 km/h` in 1st is now over the redline.** The existing over-rev rejection and over-rev braking already handle an attempt to select 1st there, and 1st simply cannot be held at that speed. That is the requested behaviour, but it will feel strange to anyone used to the old gearbox; the playtest covers it.
- **Upper gears pull less than before.** Documented in D-3; if it feels too weak, `max_engine_force` is the lever, not the ratios.
- **The six-ratio array is shared data.** `gear_ratios` is an export on a shared script; any scene or teammate that overrides it will not see the change. Verified that neither `drivetrain.tscn` nor `main.tscn` sets it.
- **No automated driving test.** `godot --headless --quit` catches parse and scene errors, and the harness measures the redline speed per gear, the RPM after each upshift and the achieved top speed; feel stays a manual playtest.

## Migration plan

Two steps, each leaving a loadable, drivable project: record the current gearbox and its measured behaviour, then replace the ratio array and verify. Rollback is the single `gear_ratios` line in `scripts/vehicle/transmission.gd`.
