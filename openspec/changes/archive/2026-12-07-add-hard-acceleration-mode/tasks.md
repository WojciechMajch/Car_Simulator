# Tasks

Every step below leaves the project loadable. The engine cap and the input action are in place before anything reads them, and the hard lane scene is wired before `carscript.gd` updates it.

**Note for this environment:** `godot` is not on `PATH` here, so no task that would run the headless load was run. Anything audible or feel-related is `needs manual playtest`.

## 1. Record the baseline

- [x] 1.1 Confirm the rev limit is one value read in four places: `grep -n "redline_rpm" scripts/vehicle/engine.gd` shows the free-rev target, the target clamp, the `engine_rpm` clamp and `is_limiter_active()`.
- [x] 1.2 Confirm the limiter already cuts drive force rather than speed: `is_torque_allowed()` gates `Drivetrain._calculate_wheel_force()`, which returns 0 while it is false.
- [x] 1.3 Confirm the three hard tracks exist with an `.import` each, and that `car_sounds_acceleration_hard_loop.mp3.import` had `loop=false` before this change.

## 2. Add the rev cap to the engine

- [x] 2.1 `CarEngine` gains `@export var light_acceleration_rpm: float = 3200.0` in its own `Acceleration Modes` group. Verify `grep -n "light_acceleration_rpm" scripts/vehicle/engine.gd` shows the export, `get_rev_limit_rpm()` and the doc comment.
- [x] 2.2 `CarEngine` gains `_light_acceleration`, `set_light_acceleration()`, `is_light_acceleration()` and `get_rev_limit_rpm()`, returning `light_acceleration_rpm` or `redline_rpm`. Verify by reading that `get_rev_limit_rpm()` is the only place the choice is made.
- [x] 2.3 Replace the four `redline_rpm` ceilings with `get_rev_limit_rpm()`: the free-rev target, the blended-target clamp, the `engine_rpm` clamp and `is_limiter_active()`. Verify `grep -c "rev_limit_rpm" scripts/vehicle/engine.gd` counts the local in `update()` plus those uses, and that `redline_rpm` is still read by the over-rev braking and engine-braking terms, which stay at the real redline.
- [x] 2.4 Leave idle, stall detection, creep, over-rev braking and engine braking untouched. Verify `grep -n "stall_rpm\|idle_rpm\|engine_braking_torque" scripts/vehicle/engine.gd` is unchanged from before this change.

## 3. Expose the mode through the coordinator

- [x] 3.1 `Drivetrain` gains `toggle_acceleration_mode()`, `is_light_acceleration()` and `get_rev_limit_rpm()`, each delegating to the engine, next to the existing `toggle_engine()`. Verify the three functions contain no state of their own.
- [x] 3.2 Confirm the mode is read in exactly one other place, the drive-force scale of 8.2, and nowhere else: `grep -n "is_light_acceleration" scripts/vehicle/drivetrain.gd` shows the delegation and the force-scale test.

## 4. Add the `Ctrl` action

- [x] 4.1 Add `toggle_acceleration_mode` to `project.godot` with `physical_keycode=4194326` (`KEY_CTRL`), deadzone `0.2`, following the existing `engine_start_stop` block exactly. Verify `grep -c "^toggle_acceleration_mode=" project.godot` returns 1 and `grep -n "4194326" project.godot` shows the new event only.
- [x] 4.2 Read it once per frame with `Input.is_action_just_pressed("toggle_acceleration_mode")` and call `drivetrain.toggle_acceleration_mode()`. Verify `grep -n "toggle_acceleration_mode" carscript.gd` shows exactly one call and that `grep -c "get_action_strength" carscript.gd` is still 4.

## 5. Build the hard lane

- [x] 5.1 `AccelerationAudio.update()` takes `selected: bool`; an unselected or engine-off lane calls `stop()`, which clears the throttle latch, so selecting a lane mid-hold starts its attack track. Verify the guard reads `if not engine_running or not selected:`.
- [x] 5.2 Create `scripts/audio/hard_acceleration_audio.tscn`: the same script with `Attack`, `Loop` and `Release` players and `node_paths` covering all three, using `car_sounds_acceleration_hard.mp3`, `car_sounds_acceleration_hard_loop.mp3` and `car_sounds_acceleration_hard_release.mp3`. Verify all three `ext_resource` paths exist.
- [x] 5.3 Set `loop=true` in `Sounds/car_sounds_acceleration_hard_loop.mp3.import`. The component also forces the flag in `_ready()`, so a reimport cannot leave the hard loop one-shot.
- [x] 5.4 Instance it under `Car` in `main.tscn` as `HardAccelerationAudio`, add `@export var hard_acceleration_audio: AccelerationAudio` to `carscript.gd`, and add the path to the `Car` node's `node_paths`. Minimal edits: no reformatting, no `uid=` or existing `ext_resource` ID changes. Verify `grep -n "hard_acceleration_audio\|HardAccelerationAudio\|1_aha" main.tscn carscript.gd`.

## 6. Drive both lanes

- [x] 6.1 In `carscript.gd`, after the stall check, sample `drivetrain.is_light_acceleration()` and `drivetrain.is_engine_running()` once and pass them to both lanes: light with `light_acceleration`, hard with `not light_acceleration`. Verify each lane gets exactly one update and they are complementary.
- [x] 6.2 Idle suppression becomes the OR of both lanes' `is_active()`. Verify `grep -n "set_idle_suppressed" -A 2 carscript.gd` shows the OR.

## 7. Verification

- [x] 7.1 Static checks all green: `get_action_strength` still 4 in `carscript.gd`; exactly one `apply_central_force` and one `acceleration_audio.update` / `hard_acceleration_audio.update`; no `Input.` in the audio scripts; every new path exists; `main.tscn` has one `1_aha` ext_resource and one `HardAccelerationAudio` node.
- [ ] 7.2 Headless load: `godot --headless --quit --path .` exits 0 with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines. Not run: `godot` is not on `PATH` here.
- [x] 7.3 Confirm the mode reaches the whole chain by reading it once: `carscript.gd` -> `Drivetrain.toggle_acceleration_mode()` -> `CarEngine.set_light_acceleration()` -> `get_rev_limit_rpm()` -> `is_limiter_active()`.

## 8. Finishing touches from the first playtest

- [x] 8.1 light-mode cap reaches the full value in every gear: `CarEngine.get_limiter_band_rpm()` returns `0.0` in light acceleration and `limiter_band_rpm` for the redline, and `is_limiter_active()` subtracts it. Verify `grep -n "get_limiter_band_rpm" scripts/vehicle/engine.gd` shows the definition and exactly one call.
- [x] 8.2 Light acceleration is gentler: `Drivetrain.light_acceleration_force_scale` (0.7) in its own `Acceleration Modes` group, applied to the drive term only, not to creep, engine braking, over-rev braking or stall braking. Verify `grep -n "light_acceleration_force_scale" scripts/vehicle/drivetrain.gd` shows the export and one use inside `_calculate_wheel_force()`.
- [x] 8.3 Engine speed drops faster when the throttle closes: `CarEngine.rpm_fall_response` (8.0) used through `lerpf(rpm_fall_response, coupled_rpm_response, speed_coupling)` when the target is below the current speed. Verify `grep -n "rpm_fall_response" scripts/vehicle/engine.gd` shows the export, the doc comment and the one fall-rate branch.
- [x] 8.4 Mode indicator: a `Modelabel` after `Gearlabel` in `main.tscn`'s dashboard, set in `update_dashboard()` from `drivetrain.is_light_acceleration()`. Verify `grep -n "Modelabel" main.tscn carscript.gd` shows one node and one lookup, and that the `unique_id` is not duplicated in the scene.
- [x] 8.5 Re-run the engine/drivetrain equations numerically (the Godot binary is still not on `PATH`): with the band at zero and the scale at 0.7, full throttle reaches `3200 RPM` in all six gears (previously `3177/3158/3153/3151/3151/3150`); releasing from 3200 in neutral reaches `idle_rpm + 80` in `0.40 s` instead of `1.10 s`; a scale of `0.5` would leave 6th at `2767 RPM`, which is why 0.7 is the default.

### Needs manual playtest

1. Launch, hold `W`: the RPM must stop at 3200 in every gear, including 2nd to 6th, and the car must stop accelerating at the speed that gear allows.
2. Press `Ctrl`, hold `W`: the RPM must run to the redline (about 6500), and the car must pull harder in the same gear.
3. Check the dash: the RPM needle must sit at 3200 at full light throttle in neutral, and at 6500 in hard. `MODE:` must read `LIGHT` on launch and change with `Ctrl`.
4. Release `W` at 3200 in neutral: the needle must drop to idle in well under a second, without hanging.
5. Light mode from a standstill in 1st: the car must feel gentler than hard mode, and still reach 3200 in 1st and in each gear after a shift.
4. Hold `W` in light mode, press `Ctrl` mid-pull: the light track must stop and the hard attack track start, then loop.
5. Same in reverse (hard to light), and confirm no two tracks overlap.
6. Confirm only one lane ever sounds, and that the idle loop stays silent under either lane and returns after the release track.
7. Confirm the mode toggle does not disturb the idle, creep, clutch, braking or the ignition sequence.
8. Confirm the light cap does not make high gears unusable in a way that feels broken, since 3200 RPM in 5th and 6th is far below the drag-limited top speed.
