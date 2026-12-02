# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Current state.** The drivetrain chain is `max_engine_force` → `engine_torque_equivalent = max_engine_force * wheel_radius / reference_ratio` → `drive_force = engine_torque_equivalent * throttle * |gear_ratio * final_drive| / wheel_radius * engagement` (`scripts/vehicle/drivetrain.gd`). `reference_ratio` is the lowest forward gear's driveline ratio, so 1st gear at full throttle applies exactly `max_engine_force` and every other gear applies it scaled by ratio. `carscript.gd` owns the body: `_apply_drivetrain_force(drive_force_n)` is the only caller of `apply_central_force` and already sums the drive force with rolling resistance, air drag and lateral grip.

**Measured baseline** (headless, after the previous change): mass 1200 kg, `max_engine_force = 1800` N, 1st gear applies 1800 N, 1.35 m/s², 0→61.3 km/h in 14.5 s and 68.3 km/h at 16.5 s where the limiter holds it. Top speeds measured 68.3 / 104.0 / 145.5 km/h in 1st-3rd, 4th still climbing at 115.1 km/h after 100 s. There is no input that decelerates the car at all - `accelerate`, `reverse`, `steer_left`, `steer_right`, `clutch`, `shift_up`, `shift_down` and `engine_start_stop` are the complete input map.

**Constraints from the request.** Preserve existing export and input action names. The car stays a `RigidBody3D` and force stays in one function. No other behaviour changes.

## Goals / Non-Goals

**Goals:**

- The car pulls hard enough in the low gears to feel like a car, without changing the top speed of any gear.
- A brake input that decelerates the car in either direction, from any drivetrain state, and cannot reverse it.
- Both changes land inside the existing force seam, so the `VehicleBody3D` migration is still one function.

**Non-Goals (design level):**

- No torque curve: the force is still a single value scaled by throttle and ratio, so the acceleration curve is flat per gear rather than engine-shaped.
- No brake balance, ABS, lock-up or tyre slip: braking is one body force, like the resistance forces it joins.
- No engine braking below the redline, no handbrake, no brake lights or HUD readout.
- No change to `max_speed` semantics: it still suppresses drive only.

## Decisions

### D-1 Raise `max_engine_force` to 5400 N instead of changing the gear ratios

**Decision:** `max_engine_force` goes from `1800.0` to `5400.0` on `Drivetrain`. Nothing else in the force chain changes.

**Rationale:** `max_engine_force` is defined as the full-throttle tractive force in the lowest forward gear, so it is the single number that sets acceleration in 1st and scales every other gear by its ratio. Raising it therefore makes the low gears, which have the most force multiplication, the biggest winners - exactly the requested shape - while leaving redline speeds untouched, because those depend on gear ratios and `redline_rpm` only. Three times the force takes 1st gear from 1.35 m/s² to 4.35 m/s² (0.44 g, a plausible sporty-car figure) and 1st-gear redline from ~14 s to ~4.4 s.

**Consequences, accepted:**

- **Top gear is now clamp-limited, not drag-limited.** 4th's drag equilibrium moves from ~153 km/h to ~295 km/h, above `max_speed = 180` km/h, so the clamp is what stops the car in 4th again. The car reaches 180 km/h in about 8.6 s of 4th-gear acceleration from its 146.6 km/h entry, and then sits in a small limit cycle around the clamp as drive is cut above it and resumes below it. That cycle is ~0.02 m/s per frame at 60 Hz - invisible.
- **The rev limiter overshoots slightly more.** At the redline the drive force drops from 5400 N to zero in one frame, so speed overshoots until the proportional over-rev brake catches it. At 4.35 m/s² the worst-case overshoot per frame is 0.073 m/s (0.26 km/h), which is ~9 RPM in 1st; the previous 1.35 m/s² produced ~3 RPM. Still far inside the 50 RPM `limiter_band_rpm`.
- **Braking distance from 100 km/h is about 51 m**, roughly doubling the total stopping distance from drive-and-drag alone - see D-3.
- **Fuel for later tuning:** `max_engine_force` stays an export, so the whole acceleration range is one inspector value away if 0.44 g feels too strong in the playtest.

**Alternatives:** raising the low-gear ratios - would change every redline speed and every downshift protection limit, so it is not "no other behaviour changes"; adding a per-gear torque multiplier - a second tuning table for the same effect and a step towards the torque curve that this change explicitly does not build; leaving the force and shortening `shift_time` - changes the wrong thing, shifts are not what feels slow.

### D-2 The brake is a new input action bound to Space

**Decision:** `project.godot` gains a `brake` action with one event, the Space key (`physical_keycode = 32`), and `carscript.gd` reads it with `Input.get_action_strength("brake")` once per frame in `_physics_process`, beside the other four reads. The eight existing actions are untouched.

**Rationale:** A dedicated action keeps `reverse` meaning exactly what it means today - the throttle in reverse gear - and gives the brake a strength value for free, so partial input is a gamepad trigger away later. Space is unused and is the conventional brake key. Reading it in `_physics_process` follows D-6 of the previous change: one input sample per frame, one place that reads it.

**Alternatives:** making `reverse` brake while rolling forward - no new binding, and a common arcade convention, but it overloads a key that already means "reverse throttle" and forces every future reverse behaviour to branch on speed; a separate `S`-held-brake plus a new reverse key - renames a working action, which the request forbids; an `InputEventMouseButton` right-click brake - not discoverable in this project, whose input map is entirely keyboard.

### D-3 The brake force lives in `carscript.gd` and joins the single force function

**Decision:** `carscript.gd` gains

```gdscript
@export_group("Braking")
## Brake force at full input, in N.
@export var brake_force: float = 9000.0
```

`_apply_drivetrain_force(drive_force_n: float, brake_input: float)` sums a fourth term:

```
fade     = clampf(|v| / rolling_epsilon, 0.0, 1.0)
brake_n  = brake_force * brake_input * fade
momentum = mass * |v| / delta
brake_n  = minf(brake_n, momentum)          # never decelerate through a standstill
total   += forward * (-sign(v) * brake_n)
```

and remains the only caller of `apply_central_force`.

**Rationale:** The brake is a body property - it needs `mass` and the velocity along the heading - so it belongs where the resistance forces already live, and the request's single-function rule says it must go through that function rather than a second `apply_central_force`. The sign follows the same convention as resistance: negative along the forward axis when moving forward, so reverse braking needs no special case. The `momentum` clamp is not decoration: 9000 N at 0.1 m/s is 0.125 m/s of speed change in one 60 Hz step, so without it a held brake would cross zero and push the car backwards on the next frame; rolling resistance could skip the clamp only because 176 N is small enough not to overshoot.

**Numbers:** 9000 N at 1200 kg is 7.5 m/s² (0.77 g), 100 km/h to rest in ~3.7 s over ~51 m, plus the drag and rolling terms that are already there. The value is high on purpose - this is a game brake, and the export can drop it if the playtest finds it too abrupt.

**Alternatives:** putting the brake in `Drivetrain` - it would need the body's mass and velocity passed in every frame, and braking has nothing to do with the gearbox; a separate `apply_central_force` call in `_apply_steering()` or a new helper - breaks the one-application-point rule the `VehicleBody3D` migration depends on.

### D-4 Braking is independent of gear, clutch and engine

**Decision:** The brake force does not read or change any drivetrain state. It is applied while the input is held and speed is non-zero, whatever the gear, engagement or ignition state.

**Rationale:** This is the minimum that satisfies "you can't brake while driving forward". Gating the brake on the clutch would reproduce the "car will not stop" problem in the one situation the driver most needs it, and engine-assisted braking (compression braking) is explicitly a later change with the torque curve. The brake also does not cut drive: holding throttle and brake together produces the net of the two forces, which is honest for a placeholder model, and avoids a hidden priority rule that would need its own tuning.

**Alternatives:** zeroing drive while braking - nicer against a stuck throttle, but it is an unrequested behaviour change and makes the pedal feel binary; applying the brake only in forward gears - fails the reverse case and any neutral roll.

## Sanity calculations

`mass = 1200` kg, `wheel_radius = 0.35`, `final_drive = 3.9`, ratios `[R -3.2, N 0.0, 1: 3.2, 2: 2.1, 3: 1.5, 4: 1.2]`, resistance `176.6 + 0.2756 v²` N.

| Gear | Drive force (5400 N) | Accel at rest | Time from rest to that speed | Redline speed |
| --- | --- | --- | --- | --- |
| 1 | 5400.0 N | 4.35 m/s² | ~4.4 s | 68.7 km/h |
| 2 | 3543.8 N | 2.81 m/s² | ~10.0 s | 104.7 km/h |
| 3 | 2531.3 N | 1.96 m/s² | ~20.9 s | 146.6 km/h |
| 4 | 2025.0 N | 1.54 m/s² | ~32 s | 183.3 km/h |

- **0-100 km/h:** ~4.4 s in 1st to 68.7 km/h, 0.25 s shift, ~3.1 s in 2nd to 100 km/h, so ~7.8 s total, against ~14 s just to reach 68.7 km/h before.
- **Top speeds are unchanged in 1st-3rd** because the limiter, not the force, sets them. In 4th the drag equilibrium (295 km/h) is now above `max_speed`, so the clamp binds at 180 km/h.
- **Braking:** 9000 N / 1200 kg = 7.5 m/s²; from 27.78 m/s (100 km/h) that is 3.7 s and 51.4 m, before the drag and rolling terms shave a little off.

### Measured (headless, temporary harness instancing `main.tscn`)

| Gear | Measured accel at rest | Time to its limit from rest | Measured top speed | Before the change |
| --- | --- | --- | --- | --- |
| 1 | 4.36 m/s² | 4.30 s | 68.45 km/h | 68.3 km/h at 16.5 s |
| 2 | 2.91 m/s² | 10.20 s | 104.07 km/h | 104.0 km/h |
| 3 | 2.04 m/s² | 21.20 s | 145.57 km/h | 145.5 km/h |

- **Acceleration matches the calculation** (4.36 against 4.35 m/s², 2.91 against 2.81, 2.04 against 1.96; the rising figures reflect that each gear starts from rest with the drag term still small).
- **Top speeds are unchanged**, so the limiter, not the force value, still sets them. 1st reads 0.15 km/h higher than the 68.3 km/h measured before because the limiter overshoot grows with the drive force, exactly as D-1 predicted and still well inside `limiter_band_rpm`.
- **Braking from 100 km/h in 2nd: 3.60 s over 49.6 m**, against 51.4 m predicted from 7.5 m/s² alone - closer because drag and rolling add to the brake. Holding the brake for 2 s after the stop left a worst speed of **-0.003 km/h**, i.e. the momentum clamp stopped the car without any usable reverse motion.

## Risks / Trade-offs

- **4.35 m/s² in 1st has no traction limit.** With no wheel model the car cannot wheelspin, so the full force always reaches the ground. → Accepted placeholder behaviour; the `VehicleBody3D` migration adds the limit, and `max_engine_force` is the knob until then.
- **A stiff brake at 0.77 g may feel like hitting a wall.** → `brake_force` is an export; the playtest group tunes it.
- **Holding throttle and brake together produces no defined priority.** → Documented in D-4 as the net of both forces; no hidden rule to discover.
- **The brake is a new action in a shared input map.** → Additive only: one action, one key, no rename or rebind of the existing eight, and the task verifies the count and the unchanged names.
- **Top gear now sits in a limit cycle at `max_speed`.** → Amplitude is ~0.02 m/s, far below the HUD's integer km/h resolution.
- **No automated test for feel.** → `godot --headless --quit` catches parse and scene errors, and a headless harness measures acceleration and braking distance; everything about feel is a manual playtest, labelled as such.

## Migration plan

Two steps, each leaving a loadable, drivable project: raise `max_engine_force` and measure, then add the input action, the export, the helper and the argument to the single force function. Rollback is a one-value revert for the first step and a one-function revert for the second.
