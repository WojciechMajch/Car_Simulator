# Proposal

## Why

The manual transmission "works" only because the car is a 1 kg `RigidBody3D`: `carscript.gd` has no engine or flywheel state, so `engine_rpm` is recomputed from wheel speed on every dashboard frame and snaps instantly, the clutch is a boolean that removes all force, shifting is gated on a stale input poll, and the torque scaling hides a magic `3.2` that happens to equal the 1st-gear ratio. That makes the transmission impossible to tune, impossible to extend with ignition, stalling or a real vehicle body, and it produces a dashboard that lies about what the engine is doing.

**Playtest finding (after the first implementation).** In 1st gear the car reaches roughly 500 km/h, while this change's own calculation puts the redline in 1st at 68.7 km/h. Three defects explain it, and all three belong in this change because they break the same promise - that engine speed, gearing and force describe one consistent car:

- **The car's mass is still Godot's default 1 kg.** `mass` appears nowhere in `main.tscn`, `project.godot` or any script, so `max_engine_force = 1800.0` N accelerates the car at 1800 m/s² and one 60 Hz physics frame adds 30 m/s (108 km/h). The `max_speed` clamp in `_apply_drivetrain_force()` is evaluated once per frame, so it fires only after the car is already far past the limit, and it can never bring the car back.
- **The rev limiter watches the wrong engine speed.** `CarEngine.is_limiter_active()` tests `engine_rpm`, which is the smoothed, engagement-blended value and whose target is clamped to `redline_rpm` - so it can never report an over-rev coming from the wheels. In 1st at 100 km/h the driveline turns at ~9458 RPM while the limiter sees 6500, and `_calculate_wheel_force()` uses no RPM at all, so nothing but the limiter ever cuts drive.
- **Nothing resists the car.** There is no rolling resistance and no air drag, so once the limiter does cut torque the car coasts at whatever speed it overshot to instead of settling at a top speed.

Two further claims raised before the change were verified in the existing code:

- **Clutch is read stale for shifting — confirmed.** `_input` (carscript.gd:80) gates shifts on a fresh `Input.is_action_pressed("clutch")` poll, while the physics step uses a separate `clutch_pressed` mirror set in `_physics_process` (carscript.gd:35). `_input` runs during event dispatch, before `_physics_process` of the same frame, so a shift is accepted against input state the physics step has not applied yet — and a shift key and the clutch key buffered in the same frame can disagree with each other. The same action is read in two places, which is the root cause rather than a symptom.
- **Car mass is Godot's default 1 kg — confirmed.** `main.tscn` sets no `mass` on the `Car` node (`RigidBody3D` default is `1.0`), and `mass` appears nowhere in `main.tscn`, `project.godot` or `carscript.gd`. Every force in `carscript.gd` is therefore tuned against 1 kg: 1800 N means 1800 m/s², and only the `max_speed` clamp makes the car drivable. This proposal does **not** change the mass; see the decision recorded in `design.md`.

## What Changes

- **Engine RPM becomes state with inertia.** A new `Engine` component owns `engine_rpm` and moves it toward a target each physics frame at a rate set by the existing, currently unused `rpm_response`. `idle_rpm` and `redline_rpm` stop being literals (`900.0`, `5500.0`, `7000.0`) and start driving the behaviour.
- **The clutch becomes an engagement value `0..1`** that is smoothed toward the existing `clutch` key over a configurable time, replacing the `clutch_pressed: bool` flag. Transmitted force scales with engagement.
- **RPM follows the driveline when the clutch is engaged.** With engagement approaching 1 the target is `wheel_rpm * |ratio| * final_drive`; with engagement at 0 it is a free-rev target between `idle_rpm` and `redline_rpm`. Intermediate engagement blends the two, so releasing the clutch pulls the needle toward road speed instead of snapping it.
- **Shifting follows rules instead of a poll.** Shifts are accepted only while clutch engagement is below an exportable threshold, take a short exportable shift time during which zero torque is transmitted, and are rejected when unsafe — into reverse while rolling forward, and any shift that would put the driveline above `redline_rpm`.
- **Rev limiter at `redline_rpm`** cuts torque and prevents RPM from exceeding the redline, replacing the hard-coded `7000.0` clamp.
- **One ratio path for RPM and force.** `final_drive` and `gear_ratios` are used consistently for both the RPM link and the force conversion; the `3.2` divisor in the force line is replaced by a value derived from `gear_ratios`; `max_speed` and `wheel_radius` stay single-source.
- **Engine, clutch and transmission are extracted into separate components** in reviewable steps, behind one `Drivetrain` coordinator that `carscript.gd` talks to. Force application stays in a single function of `carscript.gd` so the later `VehicleBody3D` migration can replace exactly that function.
- **Gear names are derived** from `gear_ratios` (reverse/neutral/forward from the sign of the ratio and the order of positive ratios) instead of the hard-coded `["R", "N", "1", "2", "3", "4"]` array.
- All input for the drivetrain is read in `_physics_process` only; `_input` no longer reads the same actions, which removes the stale-clutch class of bug.
- **The car's mass becomes explicit.** `main.tscn` sets `mass = 1200.0` instead of inheriting 1 kg, so forces, the speed clamp and the resistance forces all mean something. The value and its consequences are recorded as a decision in `design.md` (D-11).
- **The limiter and the over-rev test use the speed the engine is forced to turn**, `|gear_ratio * final_drive| * wheel_rpm` blended toward the held engine speed by clutch engagement, instead of the smoothed value that is clamped to the redline (D-12).
- **Over-rev protection.** With the clutch engaged and the driveline above `redline_rpm`, drive torque is zero and an engine-braking force proportional to the overspeed is applied opposing rotation (D-13).
- **Rolling resistance and air drag** as exported values, summed with the drivetrain force in the same single force function, so the car reaches a stable top speed instead of coasting forever (D-14).
- **A temporary debug print** of mass, gear, speed, engine RPM and wheel-coupled RPM, used to measure the playtest finding and removed again in the last task of that group (D-15).

### Not in this change

Starter and ignition state machine, stalling, engine braking below the redline, a torque `Curve` resource, the `VehicleBody3D`/`VehicleWheel3D` migration, suspension and tyres, dashboard redesign. Each is named so a later change can own it. Over-rev braking above the redline is added, because without it an over-revving car has no way back below the redline.

## Capabilities

### New Capabilities

- `drivetrain/engine-rpm`: engine RPM as state with inertia, idle and free-rev targets, the driveline link, and the rev limiter.
- `drivetrain/clutch`: clutch engagement as a smoothed `0..1` value and how it scales transmitted torque.
- `drivetrain/transmission`: gear ratios and final drive, gear selection and naming, shift rules and shift timing, and conversion of the drivetrain into one wheel force.
- `drivetrain/resistance`: rolling resistance and air drag, and their place in the single force application.

### Modified Capabilities

None. `openspec/specs/` is empty, so every capability here is new; the existing transmission behaviour is captured in the deltas as the behaviour being replaced.

## Impact

- **`carscript.gd` (shared script — needs team coordination).** Loses its engine/gearbox/HUD math, keeps steering, wheel visuals, `max_speed` clamp and the single `_apply_drivetrain_force()` function. Existing exports `acceleration`, `steering_force`, `wheel_radius`, `max_engine_force`, `idle_rpm`, `redline_rpm`, `rpm_response`, `max_speed`, `gear_ratios`, `final_drive` keep their names, but the drivetrain ones move to the component that owns them.
- **`main.tscn`.** One `Drivetrain` node instanced under `Car` and an exported node reference on `Car`, following the existing `CameraFollowCar` pattern (`node_paths=PackedStringArray("target")`), plus an explicit `mass = 1200.0` on `Car`, a zero-friction `PhysicsMaterial` as `physics_material_override`, and `linear_damp_mode`/`linear_damp` set so Godot's default 0.1/s linear damping does not resist the drivetrain (design D-16). Both engine defaults were invisible at 1 kg and together exceed the drive force at 1200 kg: contact friction alone is ~11,760 N against 1800 N. No other structural change; the large model and collision resources are untouched.
- **Steering and the test map (follow-up, D-17/D-18).** `carscript.gd` keeps the `steering_force` export name but its meaning changes to yaw torque per rad/s of yaw-rate error, and gains `steering_max_yaw_rate`, `steering_full_yaw_speed` and `lateral_grip`; `main.tscn`'s ground becomes 250 x 4000 m with the walls moved out and a fourth wall closing the open side, so the per-gear redline speeds are actually reachable.
- **`carscript.gd` gains the resistance exports** (`rolling_resistance_coefficient`, `drag_coefficient`, `frontal_area`) because they depend on the body's `mass` and are applied by the one force function that lives there.
- **New files.** `scripts/vehicle/engine.gd`, `scripts/vehicle/clutch.gd`, `scripts/vehicle/transmission.gd`, `scripts/vehicle/drivetrain.gd`, `scripts/vehicle/drivetrain.tscn`, and the capability `specs/drivetrain/resistance/spec.md`.
- **`project.godot`.** Unchanged — no new input actions and no changes to `accelerate`, `reverse`, `clutch`, `shift_up`, `shift_down`, `engine_start_stop`, `steer_left`, `steer_right`.
- **Preserved behaviour.** Gear count, ratio values, `final_drive`, `wheel_radius`, `max_speed` clamp, reverse direction, steering, camera, HUD label layout and text format, and the effective full-throttle force in 1st gear. Because the replaced `3.2` divisor equals `|gear_ratios[2]|`, the force numbers are unchanged at today's exported values.
