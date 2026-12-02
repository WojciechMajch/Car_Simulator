# Design

## Context

**Where the force is made.** `Drivetrain._calculate_wheel_force()` (`scripts/vehicle/drivetrain.gd`) already returns one signed wheel force: neutral gives `0`, an over-rev returns engine braking, and otherwise it returns drive force plus closed-throttle engine braking. `CarEngine` has no force path of its own; `carscript.gd` applies whatever the coordinator returns through its single `apply_central_force`. A stall therefore already returns `0 N`, because `engine.is_torque_allowed()` is false when the engine is not running.

**What a stall looks like today.** `CarEngine.stall()` calls `set_running(false)` and emits `engine_stalled`. `is_engine_running()` is false for both a stall and a key-off, so nothing downstream can tell them apart today, and `engine.gd` keeps no stall state after the signal.

**Measured coasting after a stall** (`add-gear-speed-bands-and-stalling`): a stall at `19.8 km/h` in 6th rolled at `18.7 km/h` two seconds later. That is about `0.15 m/s²`, consistent with rolling resistance (`176 N`) and drag, and it takes tens of seconds to stop.

**Why creep stalls today.** `CarEngine.update()` blends the RPM target from free-rev (idle plus throttle) toward driveline speed by `speed_coupling`, and floors it at `throttle_support_rpm * throttle` (`1500 RPM` at full throttle, `0` at closed throttle). With the clutch engaged and the throttle closed, the target is the driveline speed, so releasing the clutch at rest drags the engine from `900 RPM` to `0 RPM` and the stall rule fires after `0.25 s` (measured at `0.28 s`).

**Creep speed arithmetic.** `creep_speed = 8 km/h = 2.222 m/s`; with `wheel_radius = 0.35`, `final_drive = 3.9` and 1st gear `4.89`, `rpm = 2.222 / 0.35 * 60 / TAU * 4.89 * 3.9 = 1156 RPM`. At that speed in 1st the engine would sit `256 RPM` above idle.

**Constraints.** Keep the component split (engine state in `CarEngine`, the chain in `Drivetrain`, `Transmission` owns gears), keep every tunable an `@export`, keep `carscript.gd` and the scenes untouched, and treat feel as a manual playtest.

## Goals / Non-Goals

**Goals:**

- A stalled car loses speed quickly and comes to rest without rolling backwards.
- A key-off engine behaves exactly as before (coasts).
- 1st gear at closed throttle, clutch released and the engine idling creeps forward at about `8 km/h` and does not stall.
- A full-throttle launch, reverse, neutral, the other five gears, the stall rule and every existing force path are unchanged.

**Non-Goals:**

- No clutch slip or torque-capacity model; the creep speed floor is the stand-in.
- No creep in reverse or other gears.
- No starter motor, torque curve or HUD change.

## Decisions

### D-1 Keep the stall brake in the drivetrain force path, gated on a new `is_stalled()`

**Decision:** `CarEngine` gains `_stalled`, set by `stall()` and cleared by `set_running(true)`, exposed as `is_stalled()`. `Drivetrain._calculate_wheel_force()` returns the stall braking force when `engine.is_stalled()`.

**Rationale:** The force belongs with the rest of the chain, and a stall is a distinct event that the key-off path must not share. Reusing `not is_engine_running()` would silently change what switching the engine off does while rolling - a behaviour that currently works and was not asked to change. One bool plus one getter is the smallest change that keeps the two cases apart.

**Alternatives:** brake whenever the engine is off - simpler, but it turns `engine_start_stop` into an emergency brake and changes existing behaviour; put the brake in `carscript.gd` - possible, since it owns mass and the pedal brake, but it splits one drivetrain behaviour across two scripts and changes the shared vehicle script; add a new engine state enum - more machinery than one flag needs.

### D-2 A constant force with a speed fade, not a deceleration model

**Decision:** `stall_braking_force = 12000 N` (about `10 m/s²`, `1.0 g` on `1200 kg`), scaled by `clampf(|speed| / stall_braking_epsilon, 0, 1)` with `stall_braking_epsilon = 0.5 m/s`.

**Rationale:** `Drivetrain` has no vehicle mass, and every existing wheel-force term is an `N` value scaled by speed or engagement; a force with a fade fits that pattern and needs no mass plumbing. `12000 N` stops a `20 km/h` stall in about half a second and a `7 km/h` braking stall in about a fifth of a second, which is the "fast until it hits 0" the request asks for. The `0.5 m/s` fade means the last few centimetres take a moment instead of overshooting into reverse, the same shape as `_engine_braking_force()`'s fade at `engine_braking_epsilon`.

**Alternatives:** a constant deceleration in `m/s²` - would need the car's mass in the drivetrain or the force applied elsewhere; a fixed force with no fade - the `12000 N` would reverse the car the instant it stopped; clamping the force to one step's momentum - exact, but again needs mass, and the fade gets the same result in practice.

### D-3 Scale the stall brake by clutch engagement

**Decision:** Multiply by `clutch.get_engagement()`, and return `0` early in neutral (as the existing method already does).

**Rationale:** A stalled engine only drags on the wheels through the clutch. Holding the clutch in, or shifting to neutral, releases the car to coast, which is what a driver expects after an accidental stall and keeps the rule physically honest instead of bolting a brake to the chassis.

**Alternatives:** apply the brake regardless of the clutch - makes the clutch pedal do nothing after a stall, which contradicts the rest of the model.

### D-4 Creep as a wheel force plus a driveline-speed floor for the engine

**Decision:** While creeping (`engine.is_running()`, `transmission.is_first_gear()`, `_throttle <= creep_max_throttle`, engagement above `0`, road speed below `creep_speed`):

- `_calculate_wheel_force()` adds `creep_force * engagement * fade` in the 1st gear direction, where `fade = clampf((creep_speed - speed) / creep_fade_band, 0, 1)` in km/h.
- `update()` replaces the driveline speed handed to the engine with `maxf(driveline_rpm, creep_driveline_rpm)`.

**Rationale:** Without the floor the engine is blended straight to the wheel driveline speed by engagement, so at rest it is dragged to `0 RPM` and the stall rule fires - the creep force could never save it. The floor is exactly the clutch slip the model lacks: while the car is slower than creep speed, the clutch slips and the engine turns at the creep speed's driveline speed (`1156 RPM` in 1st). It also explains the HUD: engine speed reads about `1130-1160 RPM` while the car crawls, as a real manual does.

`creep_force = 2500 N` overcomes the closed-throttle engine braking in 1st (`~388 N`) and rolling resistance (`~176 N`). With `2500` and a `0.7 km/h` fade band, the equilibrium is `8 - 0.7 * 565 / 2500 = 7.84 km/h`, so the car settles just under the requested `8 km/h` instead of surging past it. At rest the force is `2500 N` (`2.08 m/s²` of creep push) and it eases off as the car approaches speed.

**Alternatives:** a real clutch slip state with torque capacity - the right answer and the direction the drivetrain skill points, but a rewrite of the RPM subsystem; floor the engine at `idle_rpm` whenever the clutch is engaged - kills stalling in every gear, not just 1st; a fixed creep force with no speed floor - stalls the engine, which is the bug being fixed.

### D-5 Creep is 1st gear only, and only at closed throttle

**Decision:** Gate on `Transmission.is_first_gear()` (first entry in the derived forward map) and `_throttle <= creep_max_throttle = 0.05`. Pressing `accelerate` stops creep entirely.

**Rationale:** The request names 1st gear. Idle creep in 2nd-6th would need a different gear ratio each time and would make the car creep at 20-70 km/h; reverse creep is a separate feature. The throttle threshold keeps a launch unchanged: at `1.0` throttle the wheel force is still the normal `5400 N` in 1st, with no `2500 N` added.

**Alternatives:** creep in any forward gear with the ratio-derived speed - a larger, unrequested change; creep in reverse too - not asked for and would need its own speed.

## Measured (headless, temporary harness instancing `main.tscn`)

Harness: `--headless --fixed-fps 60`, instancing `main.tscn`, engine started with `set_running(true)`, gears selected directly, exports read back from the live node.

| Check | Result |
| --- | --- |
| Exports read at runtime | `creep_speed 8.00`, `creep_force 2500.0`, `creep_fade_band 0.70`, `creep_max_throttle 0.05`, `stall_braking_force 12000.0`, `stall_braking_epsilon 0.50` |
| Creep from rest, 1st, closed throttle | `5.91 km/h` after `1 s` (wheel force `2112.3 N`), `7.84 km/h` after `2 s`, then steady at `7.84 km/h` through `8 s` |
| Engine speed while creeping | `1156 RPM` throughout, engine running, `is_stalled()` false |
| Pedal brake held for `2 s` from creep | `0.12 km/h`, engine still running at `1156 RPM`; back to `7.84 km/h` `3 s` after release |
| Full throttle from rest in 1st | `5400.0 N`, `44.7 km/h` after `3 s` at `6454 RPM` - creep adds nothing |
| Stall in 6th at `20 km/h` | stall at `0.27 s` and `19.22 km/h`; standstill at `0.88 s` (`0.61 s` after the stall) |
| Speed after that stall | `0.000 km/h`, RPM `0`, wheel force `0 N`; backwards peak `0.0000 km/h` over the next `3 s` |
| Restart after that stall | `is_stalled()` false, wheel force `0 N` |
| Braking stall in 3rd from `30 km/h` | stall at `0.83 s` and `6.06 km/h`; stopped at `3.02 s`, engine off |
| Key-off in 3rd from `30 km/h` | `28.83 km/h` after `2 s`, `is_stalled()` false, wheel force `0 N` - coasts |
| Reverse at rest, closed throttle | no creep, stalls, engine off |

- **Creep lands exactly on the arithmetic.** The equilibrium is `8 - 0.7 * 565 / 2500 = 7.84 km/h`, and the harness reads `7.84` from `2 s` onward. Engine speed `1156 RPM` matches 8 km/h in 1st (`2.222 / 0.35 * 60 / TAU * 19.071`), so the clutch-slip floor behaves as designed.
- **The creep force is the full term.** At `5.91 km/h` the wheel force is `2112.3 N`: `2500 N` of creep less `388 N` of closed-throttle engine braking. As speed reaches `7.84 km/h` the force falls to `177.7 N`, exactly the resistance the car is overcoming, so it holds speed without surging.
- **Creep does not stall.** The engine keeps running through 8 seconds of creep with the RPM above idle, and `is_stalled()` stays false. The brake test leaves the engine running too.
- **A stall now stops the car.** Standstill comes `0.61 s` after a `19.2 km/h` stall, against a coast that still read `18.7 km/h` two seconds after a stall of the same kind. There is no backwards motion afterwards (`0.0000 km/h` peak over three seconds), so the fade works.
- **Only a stall brakes.** Switching the engine off at `30 km/h` in 3rd leaves `28.83 km/h` after two seconds with `0 N` from the drivetrain - the old coasting behaviour.
- **Everything else is untouched.** A full-throttle launch still measures `5400 N` in 1st and reaches `44.7 km/h` in 3 s, reverse still stalls at rest with no creep, and neutral and the higher gears take the unchanged code paths.
- **Deviations:** none between the predicted creep equilibrium, creep RPM and stall stop distance and the measured values. Feel is not measured - see the playtest list in `tasks.md`.

## Consequences and risks

- **1st gear no longer stalls at closed throttle.** Braking to a stop in 1st, or dumping the clutch at rest in 1st, now creeps. That is what idle creep means, and stalls remain in 2nd-6th, by lugging, and by braking in a higher gear. The manual playtest checks that this reads as intended.
- **Creeping into a wall or holding the brake.** Creep pushes with `2500 N` against a `9000 N` pedal brake; at a dead stop the pedal brake's fade yields no force, exactly as it already does with the throttle held, so the car may inch while the brake is held at rest. No new problem, but worth watching in the playtest.
- **The stall brake is strong.** `12000 N` is over twice the 1st-gear drive force, so a stall is abrupt. The export is the single tuning lever if it feels like a wall.
- **The driveline-speed floor is a stand-in.** It is read by the engine's over-rev limiter and governing speed too, so a creeping engine can never be over-revved; that is harmless at `1156 RPM`.
- **Two more force terms, no new force path.** Both are computed inside `_calculate_wheel_force()`, so `carscript.gd` still has the single `apply_central_force`.

## Migration plan

Two independent steps, each leaving the project loadable and drivable: add `_stalled`/`is_stalled()` and the stall braking term, then add `is_first_gear()`, the creep force and the driveline floor. Rollback is the two force terms, the four creep exports, the two stall exports and the `is_stalled()` flag.
