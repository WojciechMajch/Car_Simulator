# Design: Light and hard acceleration modes

## Context

`CarEngine` already owns engine speed and a rev limiter: `is_limiter_active()` compares the governing RPM with `redline_rpm - limiter_band_rpm`, `update()` clamps its target and its result to `redline_rpm`, and `Drivetrain._calculate_wheel_force()` returns no drive force while `is_torque_allowed()` is false. The audio side already has one `AccelerationAudio` component that turns throttle edges into attack / loop / release.

So both halves of this change reuse a mechanism that exists; neither needs a new one.

## D-1 The cap is a rev limit, not a speed cap

**Decision:** Add `light_acceleration_rpm` (3200) to `CarEngine` and a mode flag, and have every place that currently reads `redline_rpm` as a ceiling read `get_rev_limit_rpm()` instead: the free-rev target, the target clamp, the `engine_rpm` clamp and `is_limiter_active()`. Light mode fires the limiter exactly at the cap: `get_limiter_band_rpm()` returns `limiter_band_rpm` for the redline and `0.0` for the light cap.

**Rationale:** The request is "the RPM only goes up to about 3200". A rev limit is exactly that, and it inherits the limiter's existing behaviour: torque is cut, the car coasts at the speed that gear allows, and nothing over-revs past the cap. A road-speed cap would fight the gearbox (same speed, different RPM in each gear) and would have no reason to exist in a car game. Cutting the throttle instead of the torque would leave the engine at 3200 but keep the car accelerating, which is not what a limit means.

**Alternatives:** clamp `engine_rpm` only - the dashboard would read 3200 while the driveline and the force calculation still used the real speed, so the car would keep pulling to the redline with a dishonest needle.

**Consequence to accept:** in light mode, a car rolling faster than its gear's 3200 RPM speed reports 3200 RPM, because `engine_rpm` is clamped there. The governing RPM still sees the real driveline speed, so the limiter stays closed and the car decelerates instead of pushing. That is the same relationship the redline already has.

**Why the light cap carries no band:** the band exists because the free-revving engine only approaches the redline asymptotically, so an exact equality test would never fire. Light acceleration is different in a way that matters to the driver: the request is 3200 RPM *in every gear*, and with the 50 RPM band the car settles at `3150` in every gear, with only the inertia overshoot in 1st looking close to 3200. With the band at zero the driveline crosses the cap in every gear and the reported speed reaches the full 3200. The report is a re-run of the engine and drivetrain equations at `60 Hz` with the real exports: 3177/3158/3153/3151/3151/3150 RPM before, 3200 in all six gears after.

## D-2 The mode lives on the engine, and the coordinator exposes it

**Decision:** `CarEngine` holds `_light_acceleration` and the exports; `Drivetrain` exposes `toggle_acceleration_mode()` and `is_light_acceleration()`; `carscript.gd` calls the coordinator.

**Rationale:** The drivetrain-modeling rule is that the vehicle script talks to the coordinator only, and that each component owns its own state. The rev limit is the engine's, so the flag and the limit live there; the coordinator is a pass-through, exactly as `toggle_engine()` already is.

**Alternatives:** keep the flag in `carscript.gd` and pass a limit into `engine.update()` - the vehicle would own driving-model state, and every caller of `update()` would have to supply it.

## D-3 The hard lane is a second instance of the same component

**Decision:** `scripts/audio/hard_acceleration_audio.tscn` is the existing `AccelerationAudio` script with the three hard tracks, instanced under `Car` beside `AccelerationLight`. No new script and no duplicated logic.

**Rationale:** The request is explicit that the hard sounds "have the same structure" as the light ones, which is one component and two scenes' worth of data. A second script would be a copy of six functions that must stay identical.

**Alternatives:** one component holding both player sets - doubles the exports and needs an internal switch per stage, and the mode would then be an argument into a lane that already knows nothing about gears or the engine; a `PackedScene` variable holding the selected lane - the wiring would move into the audio scene, away from `carscript.gd`, where the rest of the composition lives.

## D-4 Selection is an argument to `update()`

**Decision:** `update(throttle, engine_running, selected)`. A lane that is not selected calls `stop()`, which silences its players and clears the throttle latch; when it becomes selected with `W` held, the next frame sees a rising edge and starts its attack track.

**Rationale:** Keeping both lanes fed every frame, with one of them inert, means the switch is a single boolean and neither lane needs to know the other exists. Clearing the latch on deselection is what makes a mid-hold mode change audible: the new lane starts from its attack track instead of jumping into a loop for a throttle press it never saw.

**Alternatives:** drive only the selected lane from `carscript.gd` and leave the other untouched - the deselected lane would keep its latch and could resume a stale loop; a separate `select()` call - two calls that must stay in step.

## D-5 The idle loop waits for whichever lane sounds

**Decision:** `engine_audio.set_idle_suppressed(acceleration_audio.is_active() or hard_acceleration_audio.is_active())`.

**Rationale:** Only one lane can be active, so the OR is the same as testing the selected one, and it stays correct if the two ever overlap during a mode change for a frame.

## D-6 `Ctrl` is its own input action

**Decision:** `toggle_acceleration_mode` in `project.godot`, physical keycode `4194326` (`KEY_CTRL`), read with `Input.is_action_just_pressed()` beside the shift and ignition keys.

**Rationale:** Every other control is an action, and an action can be rebound in the editor and is what a gamepad or a remap would use later. Keyboard event polling would put a raw key check in the same script that otherwise only reads actions.

**Alternatives:** reuse `clutch`'s neighbouring key or free key - a new key binding would invent a control the request did not ask for; `InputEventKey` in `_input()` - mixes the two input models the drivetrain rule warns about.

## D-7 What the mode does not touch

Idle, stall detection, idle creep, engine braking, the gearbox's speed bands and the resistance, braking and grip forces are unchanged: they read `redline_rpm`, `stall_rpm` or their own exports. The only driven quantities that change with the mode are the rev ceiling and the drive-force scale. This keeps the change reversible and keeps the existing stalling and creep specs true.

## D-8 Light acceleration also scales the drive force

**Decision:** `Drivetrain` gains `light_acceleration_force_scale` (0.7) and multiplies the drive force by it while the engine reports light acceleration. Creep, engine braking, over-rev braking and stall braking are not scaled - they are separate terms of the same force sum.

**Rationale:** Capping the revs alone still leaves light mode pulling with the full `5400 N` in 1st, which does not read as "light". A scale on the drive term is one line where the force is already composed, is an export, and leaves the physics of every other term alone.

**Alternatives:** scale `max_engine_force` - the same effect, but it is a property shared by both modes and the tooltip would then be wrong; raise `engine_torque_equivalent` in hard mode instead - makes hard the odd one out and changes the existing feel, which the request did not ask for.

**Verified by the same simulation:** with a scale of `0.7` and the band at zero the car still reaches 3200 RPM in all six gears, and 6th still clears its `446 N` of resistance with about `742 N` at the cap speed. `0.5` already leaves 6th stuck at `2767 RPM`, so the export has a floor worth knowing about.

## D-9 Engine speed falls faster than it rises

**Decision:** `CarEngine` gains `rpm_fall_response` (8.0). When the target is below the current speed, the convergence rate is `lerp(rpm_fall_response, coupled_rpm_response, coupling)` instead of `lerp(rpm_response, coupled_rpm_response, coupling)`.

**Rationale:** `rpm_response` is 3.0, which is right for a rise - a revving engine takes a moment - but it makes the needle hang for over a second after `W` is released, which reads as a stuck throttle. Coupled running is untouched because `coupled_rpm_response` (12.0) already dominates it; the change only speeds up the free-revving and engine-off cases.

**Alternatives:** raise `rpm_response` - the rise would become as abrupt as the fall; add a throttle filter - it would delay torque and change stalling and creep, which this change must not touch.

**Verified by the same simulation:** from 3200 RPM to `idle_rpm + 80`, `rpm_response` takes `1.10 s`, `rpm_fall_response = 8.0` takes `0.40 s`.

## D-10 The dashboard shows the selected mode

**Decision:** A `Modelabel` in the dashboard's `VBoxContainer`, set from `carscript.gd` in `update_dashboard()` to `MODE: LIGHT` or `MODE: HARD` through `Drivetrain.is_light_acceleration()`.

**Rationale:** Without it the driver has no way to tell which mode `Ctrl` selected, because 3200 RPM only shows once the car is pulling. The dashboard already reads every other value in that one function, and the getter it needs is already exposed by the coordinator.

**Alternatives:** colour the RPM label - a second visual rule to learn and no label for the mode itself; print to the console - invisible while driving.

## Risks and open questions

- **Light mode's top speed per gear.** 3200 RPM in 6th is far below the drag-limited top speed, so light acceleration makes the car feel capped in high gears. Needs manual playtest to confirm it is the intended feel.
- **Shifts are still judged against the redline**, so light mode will accept an upshift into a gear it cannot pull any further in. If that feels wrong, the fix is to pass `get_rev_limit_rpm()` into `Transmission.try_shift()`; it is deliberately not in this change.
- **The mode resets to light on every launch**, because the flag is initialised in the engine script, not saved.
