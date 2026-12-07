# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Current state.** `carscript.gd` is a single script on the `Car` node (`main.tscn:43`, `RigidBody3D`) holding exports (lines 4-15), drivetrain state (17-21), node references (23-28), `_physics_process` (31-73), `_input` (75-86) and `update_dashboard` (89-107). `open project` layout: `carscript.gd` and `CameraFollowCar.gd` sit in the project root; there is no `scripts/` folder yet, so this change introduces `scripts/vehicle/` as the first system folder.

**Verified before designing** (both claims in the request, confirmed by reading the files):

1. **The clutch is read stale for shifting.** Two independent reads of the same action exist: `carscript.gd:35` sets the `clutch_pressed` mirror inside `_physics_process`, and `carscript.gd:80` polls `Input.is_action_pressed("clutch")` again inside `_input` to gate shifts (81, 84). `_input` is delivered during input dispatch, which happens before `_physics_process` in the same frame, so at the moment a shift is accepted the physics step has not yet applied the clutch state that the shift was judged against. Pressing clutch and shift key in one frame accepts a shift while force transmission still treats the clutch as engaged. The defect is the duplicated read, not the specific frame ordering.
2. **The car's mass is Godot's default `1.0` kg.** `main.tscn` sets no `mass` on the `Car` node, and `mass` appears in neither `main.tscn`, `project.godot` nor `carscript.gd`. Consequence: `max_engine_force = 1800.0` N applied centrally to a 1 kg body implies 1800 m/s², so the car's motion is governed by the `max_speed` clamp (`carscript.gd:52`), not by its mass. This change originally left the mass alone (**D-1**); the playtest finding below supersedes that with **D-11**.

**Playtest finding, verified after the first implementation.** Driving in 1st gear reaches roughly 500 km/h where the gearing says 68.7 km/h. Read against the code, three independent defects produce exactly that kind of runaway:

1. **Mass.** 1800 N at 1 kg is 1800 m/s². One 60 Hz physics step adds 30 m/s = 108 km/h, and `_apply_drivetrain_force()` tests `absf(speed) >= drivetrain.max_speed / KMH_PER_MS` once per frame, so the clamp suppresses further force only after the car is already past the limit - and, having no resistance, it never comes back down.
2. **Governing RPM.** `CarEngine.is_limiter_active()` tests `engine_rpm`. That value is smoothed and its target is `clampf(blended_rpm, idle_rpm, redline_rpm)`, so it can never exceed the redline and never equals the wheel-coupled speed while the clutch slips or the smoothing lags. In 1st at 100 km/h the wheel turns 758 rpm and the driveline 9458 rpm, while the limiter sees 6500. `_calculate_wheel_force()` reads throttle, ratio and engagement but no RPM at all.
3. **No resistance.** Once the limiter cuts torque nothing slows the car, so the overshoot is permanent.

Consequences to design against: the limiter cannot be tested against a value that is clamped to the threshold it tests, and a speed clamp cannot be the thing that defines top speed while the body is 1 kg.

**Constraints from the request.** The car stays a `RigidBody3D` in this change; `VehicleBody3D`/`VehicleWheel3D` is a later change. Existing export names and input action names are kept. Force must be applied from a single function so the later migration can replace exactly that function. The project's `config.yaml` says "use Godot's built-in VehicleBody3D" - deliberately deviated from here, see **D-2**.

**Tooling available.** Godot `4.7.2.stable` is on `PATH`, so `godot --headless --quit` can catch parse and resource errors; no automated driving tests exist or are added.

## Goals / Non-Goals

**Goals:**

- Engine speed is state that converges toward a target, so the needle moves instead of teleporting.
- One sampled clutch value per physics frame drives every decision, ending the duplicated-input defect.
- Gear ratio and final drive appear in exactly one place, used by both the RPM link and the force conversion.
- The drivetrain lives in components that the `VehicleBody3D` migration can reuse unchanged.

**Non-Goals (design level):**

- No torque `Curve` resource: torque stays `throttle * max_engine_force`-derived, so no partial-throttle torque shape tuning.
- No engine braking below the redline: zero throttle transmits zero force, as today. Adding full negative torque needs the torque curve and stalling to feel right. **Exception:** over-rev braking above `redline_rpm` (D-13) is added, because it is the only way an over-revving car gets back below the redline.
- No slip/capacity clutch model: engagement scales the transmitted force linearly instead of clamping transmitted torque to `engagement * max_clutch_torque`.
- No stalling: running RPM is floored at `idle_rpm`.
- No new input actions and no rebinding; the dashboard keeps its three labels and text format.

## Decisions

### D-1 Keep the car mass at the default 1 kg in this change (superseded by D-11)

> Superseded by **D-11** after the playtest showed the car reaching roughly 500 km/h in 1st. Kept for the record: the reasoning below was correct about the scope of the first pass, and the retune it deferred is what D-11 now does.

**Decision:** `main.tscn` keeps no `mass` property. Recorded here, as the request requires, rather than silently changed.

**Rationale:** With the exported numbers, a plausible 1200 kg mass drops full-throttle acceleration in 1st gear to 0.15 g (see the table below), so the mass and `max_engine_force` must be retuned together. That retune changes every felt number - acceleration, top speed reach, how quickly `max_speed` is hit - which is exactly what this change is meant to preserve while it restructures behaviour. The retune belongs with the migration that replaces force application wholesale.

**Alternatives:** set 1200 kg and `max_engine_force = 5900` now, giving ~0.5 g in 1st - physically honest, but out of the requested scope and unverifiable without a playtest.

**Consequence to carry forward:** every force number in this change is still tuned against 1 kg, so the acceleration values below are not physical. Any later mass change must come with the matching force retune, not on its own.

### D-2 Stay on `RigidBody3D` and keep one replaceable force function

**Decision:** `carscript.gd` keeps extending `RigidBody3D`. All drivetrain force goes through one private function, `_apply_drivetrain_force(force_n: float)`, which owns the `max_speed` clamp and the only `apply_central_force` call for the drivetrain. Both current call sites (`carscript.gd:54`, `:56`) collapse into it.

**Rationale:** The request scopes the migration out, and one function is the seam the migration needs: its body becomes `engine_force = ...` on a `VehicleBody3D` while the callers and the whole component chain stay unchanged.

**Alternatives:** vehicle `VehicleBody3D` now - rejected as out of scope and it would invalidate the current tune twice.

### D-3 `max_engine_force` means peak wheel force in the lowest forward gear

**Decision:** Keep the name and value (`1800.0`) but define it as the full-throttle tractive force at the wheels in the lowest forward gear. The chain is anchored once and then reused:

- `reference_ratio = |gear_ratios[lowest_forward_index]| * final_drive` (= 12.48 today)
- `engine_torque_equivalent = max_engine_force * wheel_radius / reference_ratio` (= 50.5 N·m today)
- `wheel_force = engine_torque_equivalent * throttle * |gear_ratios[g]| * final_drive / wheel_radius * engagement`

Because `reference_ratio` is derived from `gear_ratios`, the literal `3.2` at `carscript.gd:49` disappears while the numbers it produced are reproduced exactly. `final_drive` is genuinely inside the chain (it cancels in the lowest gear, which is correct: holding the lowest-gear force fixed while changing final drive must not change lowest-gear force).

**Rationale:** Preserves the existing tune exactly, keeps `final_drive` in the physics rather than as decoration, and the derived 50.5 N·m engine torque is plausible for a small car engine, which is a good sign the existing exports were internally consistent apart from the mass.

**Alternatives:** reinterpret `max_engine_force` as engine torque - physically cleaner naming, but silently multiplies all forces by 12.48; rejected for behaviour preservation.

### D-4 RPM converges exponentially, using `rpm_response`

**Decision:** Each physics frame:

```
driveline_rpm = |gear_ratios[g] * final_drive| * wheel_rpm
free_rev_rpm  = idle_rpm + throttle * (redline_rpm - idle_rpm)
target_rpm    = lerp(free_rev_rpm, driveline_rpm, engagement)      # running
engine_rpm   += (target_rpm - engine_rpm) * clamp(rpm_response * delta, 0.0, 1.0)
engine_rpm    = clamp(engine_rpm, idle_rpm, redline_rpm)           # running
```

`wheel_rpm = (speed / wheel_radius) * 60.0 / TAU`, the same expression as `carscript.gd:100-101`. With `rpm_response = 3.0` the time constant is ~0.33 s and a free rev from idle to redline takes roughly one second - gradual enough to see, quick enough not to feel broken.

`engagagement` blending replaces a branch: it is the same expression for "clutch out" (`engagement = 0`), "clutch in" (`engagement = 1`) and slipping in between, which is what makes releasing the clutch pull the needle toward road speed instead of snapping it.

**Rationale:** Reuses the existing unused export, needs no new tuning data, and behaves sensibly at the boundaries. Flooring at `idle_rpm` is what deliberately suppresses stalling in this change.

**Alternatives:** `move_toward` with a fixed rpm/s rate - needs a second export and gives the same climb rate at idle and at redline, which feels wrong; full torque/inertia integration (`I * dω/dt = T_engine - T_clutch`) - the correct destination, but it needs the torque curve, engine braking and stalling, all out of scope.

### D-5 Clutch is a smoothed engagement value that scales force

**Decision:** `Clutch` owns `engagement: float`. Per frame:

```
target_engagement = 1.0 - Input.get_action_strength("clutch")
engagement = move_toward(engagement, target_engagement, clutch_engagement_rate * delta)
```

with `clutch_engagement_rate: float = 4.0` (full travel in 0.25 s; reaching the 0.15 shift threshold from fully engaged takes ~0.21 s). Transmitted force is multiplied by `engagement`.

**Rationale:** Turns the boolean into the `0..1` value the rest of the model needs, and a linear force scale gives the "release gently and it creeps" behaviour without a slip model. The rate being an export means the bite can be tuned without touching code.

**Alternatives:** real capacity clamp (`T_transmitted = min(T_engine, engagement * max_clutch_torque)`) - deferred, it needs the torque curve to be meaningful.

### D-6 All drivetrain input is read in `_physics_process`

**Decision:** `_input` stops handling drivetrain input. Per frame the vehicle samples throttle, `clutch`, `shift_up`/`shift_down` (via `is_action_just_pressed`) and `engine_start_stop` (via `is_action_just_pressed`), then passes them down. The ignition toggle keeps its current toggle-only behaviour; no starter or state machine is added.

**Rationale:** This is the fix for the verified defect: one sample, one frame, no second source. `Input.is_action_just_pressed` is reliable in `_physics_process` in Godot 4, so the toggle behaviour is preserved. The same treatment of `steer_left`/`steer_right` is not required by this change; they stay as polls in `_physics_process` (they already are).

### D-7 Component topology: one coordinator, three components, one exported reference

**Decision:**

- `scripts/vehicle/engine.gd` (`class_name CarEngine` - `Engine` is a native Godot class, so the script class cannot take that name) - owns `engine_running`, `engine_rpm`, exports `idle_rpm`, `redline_rpm`, `rpm_response`; signals `engine_started`, `engine_stopped`, `rpm_changed`.
- `scripts/vehicle/clutch.gd` (`class_name Clutch`) - owns `engagement`, export `clutch_engagement_rate`; getter `get_engagement()`.
- `scripts/vehicle/transmission.gd` (`class_name Transmission`) - owns `current_gear`, `shift_timer`, exports `gear_ratios`, `final_drive`, `shift_time`, `shift_clutch_threshold`, `reverse_shift_speed_limit`; derives neutral/reverse/forward indices from the ratios; signal `gear_changed`.
- `scripts/vehicle/drivetrain.gd` (`class_name Drivetrain`) - the coordinator: holds the three components as child nodes, exports `max_engine_force`, `wheel_radius`, `max_speed`; exposes `update(delta, throttle, clutch_input)`, `request_shift(direction)`, `get_wheel_force()`, `get_engine_rpm()`, `get_gear_name()`, `is_engine_running()`, `set_engine_running()`.
- `scripts/vehicle/drivetrain.tscn` - `Drivetrain` root with the three components as children, instanced under `Car` in `main.tscn`.
- `carscript.gd` gets `@export var drivetrain: Drivetrain` assigned in `main.tscn`, mirroring the existing `CameraFollowCar.gd` `target` pattern (`node_paths=PackedStringArray("target")` in `main.tscn`), with a `push_error` guard when unset.

Exports move to the component that owns them: `idle_rpm`, `redline_rpm`, `rpm_response` → `Engine`; `gear_ratios`, `final_drive` → `Transmission`; `max_engine_force`, `max_speed`, `wheel_radius` → `Drivetrain` (`carscript.gd` reads `drivetrain.wheel_radius` for wheel visual rotation so the radius has one source). Names are unchanged. `main.tscn` currently overrides none of these values, so relocating them changes nothing at runtime.

**Rationale:** Signals up, calls down, no hard-coded deep paths, and `carscript.gd` talks only to the coordinator - the shape the `VehicleBody3D` migration needs. Using an exported node reference instead of `$Drivetrain` follows an already-working pattern in this scene.

**Alternatives:** components as `Resource`s - cheaper to instantiate, but they cannot be inspected in the remote scene tree while tuning, which matters for a simulation project; putting all four classes in one file - fewer files, but breaks "one system per script".

**Note on the project config:** `config.yaml` lists "Use Godot's built-in VehicleBody3D and VehicleWheel3D physics" and prioritises ignition before RPM. This change keeps `RigidBody3D` and does RPM before ignition, both per the explicit request; the components are shaped so neither ordering decision costs rework.

### D-8 Gear indices and names derive from `gear_ratios`

**Decision:** Derive once from the ratio list instead of assuming index 0 is reverse and 1 is neutral:

- neutral index = the index whose ratio is `0.0` (falls back to "no neutral" if absent)
- reverse index = an index with a negative ratio
- forward indices = indices with a positive ratio, in list order; the *n*-th is forward gear *n*

`get_gear_name()` returns `R`, `N`, or the forward number as a string. Shift up/down move one step in list order; requests outside the list are rejected rather than clamped, so the top- and bottom-gear cases report a rejection instead of silently doing nothing.

**Rationale:** Removes the `["R", "N", "1", "2", "3", "4"]` literal at `carscript.gd:91-92`, and adding a 5th ratio to the export automatically adds a selectable, correctly named gear. The current list (`[-3.2, 0.0, 3.2, 2.1, 1.5, 1.2]`) derives exactly today's behaviour, so this step is behaviour-neutral.

### D-9 Shift policy lives in `Transmission`, with inputs passed in

**Decision:** `Transmission.try_shift(direction: int, engagement: float, wheel_rpm: float, redline_rpm: float) -> bool` performs every check in this order and leaves `current_gear` untouched unless all pass:

1. engagement `<=` `shift_clutch_threshold` (default `0.15`), else reject
2. target index inside the ratio list, else reject
3. target is reverse while `forward_speed > reverse_shift_speed_limit` (default `1.0` m/s), or target is forward while `backward_speed >` the same limit, else reject
4. resulting `|ratio_target * final_drive| * wheel_rpm > redline_rpm`, else reject (downshift protection)

On acceptance the gear changes immediately, `shift_timer = shift_time` (default `0.25` s) starts, and `gear_changed` fires. While `shift_timer > 0` torque and force are zero and the dashboard already shows the new gear - the "in gear, no drive" feel of a real shift. Rejections return `false` and `push_warning` once per request (requests are edge-triggered, so this cannot spam).

**Rationale:** Keeping the policy with the ratios means the coordinator stays a thin wiring layer, and passing engagement/wheel speed in keeps `Transmission` from depending on `Clutch` or `Engine`.

**Alternatives:** policy in `Drivetrain` - also defensible, but then the coordinator would need to know ratio internals; silent clamping instead of rejection - hides input mistakes and contradicts the "do not silently accept" rule.

### D-10 Frame order

```
1. read input (throttle, clutch, shift requests, ignition toggle)
2. clutch.update(delta, clutch_input)
3. transmission.tick(delta)                      # shift timer
4. drivetrain.request_shift(...) if requested    # gated on engagement
5. speed, wheel_rpm from linear_velocity
6. engine.update(delta, throttle, driveline_rpm, engagement, torque_allowed)
7. force = drivetrain.get_wheel_force()
8. _apply_drivetrain_force(force)
9. steering, wheel visuals, dashboard
```

`torque_allowed` is false when the engine is off, the shift timer is running, the gear is neutral, or the rev limiter is cutting.

After D-11 to D-14, step 7 and 8 hold two force terms: `drivetrain.get_wheel_force()` (which may be drive, zero, or negative over-rev braking) and the resistance from mass and speed. Both go into the same `_apply_drivetrain_force()`, which stays the only place that calls `apply_central_force`.

### D-11 Set the car mass to 1200 kg (supersedes D-1)

**Decision:** `main.tscn` sets `mass = 1200.0` on the `Car` node. `max_engine_force` keeps its value (`1800.0` N).

**Rationale:** The playtest finding is a units problem before it is a tuning problem. At 1 kg the force can only be limited by the `max_speed` test, which is checked once per frame against a body that gains 108 km/h per frame - so the clamp is structurally unable to hold the car. 1200 kg is plausible for the model's size, makes one frame step 0.09 km/h, and turns the clamp and the limiter into things that can act within a frame.

**Consequences, accepted:**

- Peak acceleration in 1st is 1.35 m/s² (0.14 g) and 0-68.7 km/h takes about 14 s. That is slow for a real car with this engine's 50 N·m, but it is internally consistent with the tuned force; the mass can be re-picked with `max_engine_force`, not instead of it.
- 4th is drag-limited to about 153 km/h, so `max_speed = 180` km/h becomes an unreachable safety net instead of the binding limit. The per-gear redline speeds stay what they are; they now describe the gearing limit and are reachable in 1st-3rd (see the table below).
- Every force number that was "tuned against 1 kg" is now a real force, so the numbers in the original table above remain correct as physics while their interpretation changes.

**Alternatives:** 1200 kg with `max_engine_force` raised to ~5400 N (0.45 g in 1st) - physically the better car, deliberately not applied here because the request is to fix the mass and the drag without other behaviour changes; it is the obvious next tune if the playtest calls the car sluggish. Leaving 1 kg - rejected: no force value means anything and the clamp can never hold the speed.

### D-12 Limiter and over-rev use a governing RPM, not the held engine RPM

**Decision:** `CarEngine` computes the value that governs torque and braking as

```
governance = clampf(engagement, 0.0, 1.0)
governing_rpm = lerpf(engine_rpm, driveline_rpm, governance)
```

and uses `governing_rpm` in `is_limiter_active()` and in the over-rev test of D-13. `engine_rpm` keeps the D-4 behaviour and stays clamped to `[idle_rpm, redline_rpm]`, so the dashboard never claims a speed the engine cannot have.

**Rationale:** With engagement 1 the governing value is exactly `|gear_ratio * final_drive| * wheel_rpm` - the speed the engine is physically forced to turn at, whatever the smoothing says. With engagement 0 it is the held engine RPM, which is the right thing to test when the engine is free-revving. Blending by engagement reuses D-4's principle instead of introducing a second threshold that would need its own tuning. Testing `engine_rpm` directly cannot work: its target is clamped to `redline_rpm`, so a limiter based on it can never fire because of road speed.

**Alternatives:** a hard `clutch_locked_threshold` export switching between the two values - one more number and a discontinuity at the switch; clamping `engine_rpm` itself to the driveline when engaged - makes the needle jump and re-introduces the visible over-rev the limiter is supposed to prevent.

### D-13 Over-rev handling: no drive torque plus engine braking proportional to overspeed

**Decision:** While `governing_rpm > redline_rpm` and engagement is non-zero, wheel drive force is `0.0` and an engine-braking force acts against rotation:

```
overspeed_rpm   = governing_rpm - redline_rpm
brake_torque_nm = overspeed_rpm * over_rev_braking_torque_per_rpm
brake_force_n   = brake_torque_nm * |driveline_ratio| / wheel_radius * engagement
```

`over_rev_braking_torque_per_rpm: float = 0.05` N·m per RPM is an export on `CarEngine`; the conversion to a wheel force reuses the same ratio path as drive force, so the braking is strong in 1st and weak in 4th for free.

**Sign convention, changed here.** A braking force is not a drive force with the gear's sign: drive is `sign(gear_ratio) * force_n` while braking opposes travel, which is `-sign(forward_speed) * brake_force_n`. Squeezing both through the old `get_force_direction()` multiply would push a car that is rolling backwards in a forward gear further backwards. So `Drivetrain.get_wheel_force()` now returns one value already signed along the car's forward axis, `carscript.gd` drops the `get_force_direction()` multiply, and the getter is deleted. `_apply_drivetrain_force()` still takes one number and still owns the only `apply_central_force` call.

**Rationale:** "Drive torque off" alone leaves the car rolling above the redline forever; a proportional brake is the minimum that makes an over-rev recoverable. Scaling by engagement keeps the clutch spec coherent - a released clutch transmits nothing, in either direction.

**Numbers:** 1st at 100 km/h: 2958 RPM over the redline, 148 N·m, 5274 N at the wheels, about 4.7 m/s² of deceleration with drag at 1200 kg. 4th at 190 km/h: 239 RPM over, 12 N·m, 160 N - weak in a tall gear, as it should be.

**Alternatives:** a fixed braking torque when over the redline - a cliff edge at the threshold and no way to tune intensity; also braking when the engine is under the redline - that is real engine braking and belongs to the change that adds the torque curve.

### D-14 Rolling resistance and air drag, applied by the single force function

**Decision:** `carscript.gd` exports `rolling_resistance_coefficient: float = 0.015`, `drag_coefficient: float = 0.30` and `frontal_area: float = 1.5`, with `air_density` as a named constant (`1.225` kg/m³). Per frame, from the body's own `mass` and the forward-axis speed `v`:

```
rolling_n = rolling_resistance_coefficient * mass * gravity * min(|v| / rolling_epsilon, 1.0)
drag_n    = 0.5 * air_density * drag_coefficient * frontal_area * v * |v|
```

Both oppose travel and are summed with the drivetrain force inside `_apply_drivetrain_force()`, which stays the only caller of `apply_central_force`. Two boundary rules: the `min(|v| / rolling_epsilon, 1.0)` factor (with `rolling_epsilon: float = 0.1` m/s) keeps rolling resistance from pushing a stationary car backwards or oscillating around zero, and the `max_speed` clamp now suppresses the **drive** term only, so a car above `max_speed` is slowed instead of frozen.

**Rationale:** The exports belong on the body script because they are body properties that need `mass`, which only the `RigidBody3D` has. Applying them in the same function is what the request asks for and what keeps the `VehicleBody3D` migration to one body.

**Numbers:** rolling resistance 176.6 N; drag 0.2756·v² N. With 4th gear's 675 N of drive, equilibrium is 42.5 m/s (153 km/h), so top speed becomes a property of the car rather than of a clamp.

**Simplification, recorded:** drag is computed along the car's forward axis, matching how the script already samples speed, rather than opposing the full velocity vector. A sliding or spinning car therefore feels less lateral drag than it should; acceptable while force is applied at the centre of mass.

**Alternatives:** a `PhysicsMaterial` with friction - wrong tool, it models contact friction, not aero; applying drag in the `Drivetrain` - would need the mass passed in every frame and would put body physics in the gearbox.

### D-15 Temporary debug print, removed in the same group

**Decision:** In `_physics_process`, throttled to about twice per second by an accumulating float, print one line with `mass`, gear name, speed in km/h, `engine_rpm` and `governing_rpm` (the wheel-coupled value), all through existing getters. The print is removed by the last task of the same group.

**Rationale:** The playtest reported 500 km/h and the hand-derivation above explains the mechanism, but only a measurement confirms which term dominates. Two prints per second is readable in the Godot output panel and cheap enough not to disturb the frame. Removing it in the same group means the change cannot be archived with debug output in it.

### D-16 The body's contact friction and linear damping are removed

**Decision:** `Car` gets a `PhysicsMaterial` with `friction = 0.0` as `physics_material_override`, and `linear_damp_mode = 1` (replace) with `linear_damp = 0.0`. Rolling contact and motion resistance are the explicit forces of D-14, not engine defaults.

**Rationale, both measured.** At 1 kg nothing could stall the car - 1800 N is 1800 m/s² - so two engine defaults were invisible. At 1200 kg each of them is larger than the drive force:

- **Contact friction.** The only enabled collider is a box resting on the ground (`CollisionShape3D2`: box bottom y≈1.97 against the ground's top surface at y=2.0), and neither body had a physics material, so the coefficient was the default `1.0` - about 11,760 N against 1800 N of drive. A headless run with the engine running, 1st selected and full throttle reported `get_wheel_force() = 1800 N` while the car stayed at **0.0 km/h for 8 s**. With the car's friction at 0 the same run moved and accelerated exactly as D-11 predicts.
- **Linear damping.** `physics/3d/default_linear_damp` is `0.1`/s and `RigidBody3D`'s `linear_damp_mode` defaults to *combine*, so setting `linear_damp = 0.0` alone changes nothing - measured: a byte-for-byte identical speed curve. The combined term is `0.1 * m * v`, i.e. about 1.2 kN at 10 m/s, which is why the car reached only 39 km/h at 0.42 m/s² instead of 1.35. Replacing the mode and zeroing the damp gives a flat 1.35 m/s².

**End-to-end measurement after both fixes:** engine started, 1st selected at 1.58 s, full throttle on a 240 m runway - 0 to 61.3 km/h in 14.5 s, **68.3 km/h at 16.5 s, then 68.2 km/h with `force = 0 N`** for the rest of the run. That is the 1st-gear redline speed (68.7 km/h calculated; the 50 RPM limiter band accounts for the difference) being held, which is the behaviour the 500 km/h report was missing.

**Why friction must be 0 and not small:** friction is a constant `mu * m * g`. At 1200 kg even `mu = 0.02` is 235 N, which caps 4th at ~111 km/h against its 675 N of drive; only ~0 leaves the D-14 rolling resistance as the rolling term, so the per-gear redline speeds and the 153 km/h top speed are what the car actually does.

**Consequences, accepted:** static hold on a slope and free motion damping stay absent until the `VehicleBody3D` migration supplies wheel contact. Two further limits were recorded here rather than fixed inside group 11 - steering being effectively zero at this mass, and the map's straight being too short for 2nd gear and above - and both are addressed by D-17 and D-18.

### D-17 Steering becomes a yaw-rate target, with lateral grip

**Decision:** `carscript.gd` gains `steering_max_yaw_rate = 1.2` rad/s, `steering_full_yaw_speed = 6.0` m/s and `lateral_grip = 3.0`/s. `steering_force` keeps its name but now means yaw torque per rad/s of yaw-rate error (`20000.0`). `_apply_steering()` turns the steer axis into a target yaw rate, scales it by speed, and applies `(target - actual) * steering_force` as torque. `_apply_drivetrain_force()` adds `-mass * lateral_grip * v_lateral` (vertical component removed) beside the drive and resistance forces, still through the single `apply_central_force` call.

**Rationale:** Both problems are consequences of D-11. `steering_force = 5` N·m against ~3100 kg·m² of yaw inertia is 0.0016 rad/s² - the wheel does nothing. And a constant torque is the wrong shape for a body with no friction: it keeps accelerating rotation, so holding the key spins the car and releasing it leaves the spin. A target yaw rate is self-limiting, returns to zero when released, and behaves the same at any mass. Lateral grip is needed because the frictionless body of D-16 preserves the velocity direction: turning the heading alone would make the car slide sideways forever rather than go where it points.

**Measured:** at 10 m/s, full left reaches 1.18 rad/s against the 1.2 target in ~0.5 s (0.25 s: 0.97), turns the heading 126° in 2 s, and the yaw rate decays to 0.00 rad/s within 0.25 s of release.

**Alternatives:** raising `steering_force` alone to ~6000 N·m - restores authority but keeps the spin-up problem; writing `angular_velocity.y` directly - perfectly predictable, but it overrides collisions and reads as cheating rather than as a placeholder for tyres.

### D-18 The test map's runway is lengthened to 2 km

**Decision:** `Ground` becomes 250 x 4000 m (was 250 x 250), `Wall1` and `Wall3` move to z = +2000 / -2000, `Wall2` stretches to the new length, and a mirrored `Wall4` closes the open +x side. No other scene property changes and the existing sub-resources are reused.

**Rationale:** The measured acceleration limits (D-11, D-16) need about 135 m for 1st-gear redline, ~450 m for 2nd and ~1.5 km for 3rd, so the old 250 m map could only reach 1st. With 2 km ahead of the start line all three are now reachable. 4th is not: its ~153 km/h drag equilibrium is several kilometres away, so 4th is verified as "never above the gearing limit and still climbing", not as a settled speed. The fourth wall only matters now that steering works - without it the first right turn drives off the 250 m-wide ground.

**Alternatives:** widening the map too - not needed, the car only needs straight road; a `WorldEnvironment` skybox change - unrelated.

## Sanity calculations (checked by hand against the exports)

`wheel_radius = 0.35`, `final_drive = 3.9`, `idle_rpm = 900`, `redline_rpm = 6500`, ratios `[R -3.2, N 0.0, 1: 3.2, 2: 2.1, 3: 1.5, 4: 1.2]`.

Wheel circumference = 2.199 m; at redline the wheel surface speed is 238.2 m/s.

| Gear | Ratio x final | Speed at redline | RPM at 100 km/h | Idle creep | Max speed for a downshift into it |
| --- | --- | --- | --- | --- | --- |
| 1 | 12.48 | 19.09 m/s = 68.7 km/h | 9458 (over redline) | 9.5 km/h | 68.7 km/h |
| 2 | 8.19 | 29.09 m/s = 104.7 km/h | 6207 | 14.5 km/h | 104.7 km/h |
| 3 | 5.85 | 40.72 m/s = 146.6 km/h | 4434 | 20.3 km/h | 146.6 km/h |
| 4 | 4.68 | 50.91 m/s = 183.3 km/h | 3547 | 25.4 km/h | 183.3 km/h |

- **Top speed check passes.** 4th at redline is 183.3 km/h against `max_speed = 180` km/h, so the clamp and the gearing agree: the car reaches the limiter just before the clamp. No gear is redundant - 1st is unusable above 68.7 km/h, which is why the vehicle starts in neutral.
- **Gear steps are sensible.** Ratio steps are 1.52, 1.40, 1.25; shifting up at redline drops to ~4265, ~4643 and ~5200 rpm respectively. No hole between gears.
- **Downshift protection is derivable, not arbitrary.** Each gear's redline speed is exactly its entry limit, so the "would exceed redline" rule produces the last column above with no extra tuning data.
- **Idle creep is 9.5 km/h in 1st** - fast for a real car, acceptable for this change and a consequence of the 1 kg mass; noted for the retune.
- **Force chain reproduces today's numbers.** `1800 * 2.1 / 3.2 = 1181` N in 2nd, exactly what `carscript.gd:48-49` produces now. Engine torque equivalent is 50.5 N·m.
- **Acceleration exposes the mass problem.** 1800 N at 1 kg is 1800 m/s²; at a plausible 1200 kg it is 0.15 g. This is the quantitative form of D-1 and must not be read as a validated tune.

## Risks / Trade-offs

- **Smoothing changes felt response, by design.** Clutch engagement now lags the key by design (~0.25 s) and shifts take 0.25 s of no torque, so the car will feel less immediate than the current instant-on version. → Both are exports; playtest decides the values. Listed in the playtest checklist.
- **Flooring RPM at `idle_rpm` hides the low-speed case.** In 1st at walking pace the HUD shows 900 rpm while the driveline is slower, because the clutch "slips" implicitly. → Acceptable until stalling lands; documented as a non-goal so no one tunes around it.
- **`push_warning` on rejected shifts could confuse during tuning.** → Warning text names the rule that rejected the shift.
- **Relocating exports changes where a designer looks.** `main.tscn` overrides none of them today, but if someone has unsaved editor state the values would appear to reset. → The move happens in the step that creates the owning component, and the tasks say to open the scene and confirm the inspector shows the same defaults.
- **Raising the mass changes every felt number.** Acceleration drops from "unbounded" to 1.35 m/s² in 1st, and drag adds a top speed the car cannot exceed. → Both are the point of the fix; the numbers are tabulated in D-11 and checked against the playtest in task 12.1.
- **Drag makes the top gear's redline speed unreachable (153 vs 183 km/h).** → Physically normal - real cars are drag-limited below their gearing - and the playtest checklist states it as the expected result rather than a failure. `max_speed` stays as a safety net.
- **Over-rev braking can feel like a brake, not engine braking.** 5274 N in 1st is a hard cut. → `over_rev_braking_torque_per_rpm` is an export and is tuned in the playtest.
- **A temporary `print` could be left in.** → It is added and removed inside the same task group (11.5 / 11.8), and the last task greps for it.
- **No automated test exists for the drivetrain.** → `godot --headless --quit` catches parse and scene errors; everything about feel is a manual playtest, labelled as such.
- **`acceleration` (line 4) is exported but never used.** → Left untouched; removing an export is a separate cleanup decision, not part of this change.
- **Rejection rules are untested against real play.** A `reverse_shift_speed_limit` of 1 m/s may feel wrong on a slope. → Export, tuned in the playtest.

## Migration plan

Five incremental steps, each leaving a loadable, drivable project (detailed in `tasks.md`): extract `Transmission` (behaviour-neutral) → extract `Clutch` (adds smoothing) → extract `Engine` (adds RPM inertia) → add `Drivetrain` + the single force function (`carscript.gd` stops computing) → add shift rules and remove the old code. Rollback for any step is reverting that step's files; the old path keeps working until the corresponding old lines are deleted, and `carscript.gd` is only switched over once its replacement is in place.

## Sanity calculations after the over-speed fix (mass 1200 kg, drag on)

`rolling_resistance_coefficient = 0.015`, `drag_coefficient * frontal_area = 0.45` m², `air_density = 1.225`, `gravity = 9.81`, so resistance is `176.6 + 0.2756 * v²` N. Drive force per gear is unchanged from D-3.

| Gear | Drive force | Redline speed | Drag-limited equilibrium | Net accel at rest | Net accel at redline speed |
| --- | --- | --- | --- | --- | --- |
| 1 | 1800.0 N | 19.09 m/s = 68.7 km/h | 276.3 km/h (redline binds) | 1.35 m/s² | +1.27 m/s² |
| 2 | 1181.2 N | 29.09 m/s = 104.7 km/h | 217.3 km/h (redline binds) | 0.84 m/s² | +0.64 m/s² |
| 3 | 843.8 N | 40.72 m/s = 146.6 km/h | 177.1 km/h (redline binds) | 0.56 m/s² | +0.18 m/s² |
| 4 | 675.0 N | 50.91 m/s = 183.3 km/h | 153.1 km/h (drag binds) | 0.42 m/s² | -0.18 m/s² |
| R | 1800.0 N | 68.7 km/h | as 1st | 1.35 m/s² | +1.27 m/s² |

- **Gears 1-3 are redline-limited**, so their top speed is exactly the gearing figure and the limiter is what enforces it. **4th is drag-limited at ~153 km/h**, below its 183 km/h redline - the honest outcome for a 675 N drive force, and the reason `max_speed = 180` is now unreachable.
- **1st reaches its redline in about 14 s** from rest with drag, so the playtest has a measurable expectation instead of "instantly".
- **The car is now bounded from above by physics, not by a clamp:** at 1st-gear redline speed the net force is still +1270 N, but the next 0.1 m/s of speed puts the driveline past the redline, the limiter cuts drive, and the proportional over-rev brake plus drag bring it back. That is the loop the 500 km/h result was missing.

### Measured against the calculation (headless, after D-16 to D-18)

| Gear | Calculated | Measured top speed | Deviation |
| --- | --- | --- | --- |
| 1 | 68.7 km/h | 68.3 km/h | -0.6% |
| 2 | 104.7 km/h | 104.0 km/h | -0.7% |
| 3 | 146.6 km/h | 145.5 km/h | -0.8% (still climbing at 110 s) |
| 4 | 183.3 km/h gearing, ~153 km/h drag equilibrium | 115.1 km/h after 100 s from rest | drag-limited, far from equilibrium in that distance |

The first three sit just under the gearing limit because the limiter cuts within `limiter_band_rpm = 50` of the redline - about 0.8% at 6500 RPM - so the deviation has the expected sign and size. 4th's figure is not a shortfall against a reachable limit: its best acceleration in top gear is 0.42 m/s² and its equilibrium is several kilometres away.

## Open Questions

None that affect the specs, the approach or the task breakdown. The exported values expected to be tuned by playtest are `shift_time`, `clutch_engagement_rate`, `over_rev_braking_torque_per_rpm`, `rolling_resistance_coefficient`, `drag_coefficient` and `frontal_area`.
