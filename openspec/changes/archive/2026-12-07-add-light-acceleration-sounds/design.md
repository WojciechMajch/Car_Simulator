# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Current throttle path.** `carscript.gd` samples every input once per physics frame and hands the throttle to `drivetrain.update(delta, accelerate_input, reverse_input, clutch_input, speed)`. `Input.get_action_strength("accelerate")` is 0 or 1 for the keyboard binding (`W`, deadzone 0.2), so a held key is a full-throttle edge rather than an analogue value. The drivetrain turns `accelerate_input` into `_throttle` for forward gears and `reverse_input` into it in reverse.

**Current audio.** `EngineAudio` (`scripts/audio/engine_audio.gd`) owns the ignition start sequence: `Crank` -> `Ignition` -> looping `Idle`, driven by `play_start_sequence()` and `stop()`, with the sequence advanced by each player's `finished` signal. It is a presentation component instanced under `Car` and called from `carscript.gd`. Nothing else in the project plays sound.

**Structure conventions.** One system per script under `scripts/<system>/`, `class_name` for anything another script references, references wired by `@export` node paths assigned in the scene, and presentation kept out of the drivetrain. Shared `carscript.gd` edits stay minimal and coordinated.

**Constraints.** Preserve every export and input action name; do not touch force, RPM, gearing, the HUD or the drivetrain scripts; make minimal `.tscn` edits with no `uid=` or `ext_resource` ID changes.

## Goals / Non-Goals

**Goals:**

- Pressing `W` on a running engine plays attack, then a repeating loop for as long as it is held.
- Releasing `W` plays the release track, from the attack stage as well as from the loop stage.
- The lane is timed by the sound files, so replacing one re-times it with no code change.
- A stopped or stalled engine makes the lane silent.
- No driving behaviour changes at all.

**Non-Goals (design level):**

- No hard-acceleration lane, key or lane-selection rule.
- No RPM- or load-pitched acceleration sound, and no crossfade into the idle loop.
- No positional audio, buses or mixer work.
- No new input action, and no reverse-acceleration lane.

## Decisions

### D-1 `AccelerationAudio` is a second presentation component, not part of `EngineAudio`

**Decision:** `scripts/audio/acceleration_audio.gd` (`class_name AccelerationAudio`, `extends Node`) owns three players - `Attack`, `Loop` and `Release` - exposes `update(throttle, engine_running)` and `stop()`, and is instanced next to `EngineAudio` under `Car`. `carscript.gd` gains `@export var acceleration_audio: AccelerationAudio`.

**Rationale:** The two lanes have different triggers (an edge of a key press versus a held throttle), different state (a one-shot start sequence versus a latched hold) and different lifetimes - the idle loop runs for as long as the engine does, while the acceleration loop ends the moment `W` is released. Folding them into one script would mean a state machine that has to keep the two independent. Separate components also let the hard lane arrive as its own scene without touching the ignition code.

**Alternatives:** add the players and an `update_throttle()` to `EngineAudio` - saves one node and one export, but couples the idle loop to the acceleration lane and puts the hard lane's later growth into a script named for the engine start; a generic `CarAudio` manager with sub-lanes - the right shape once there are three or four lanes, but premature for two and it would require rewriting the working ignition sequence.

### D-2 The lane is polled per frame from `carscript.gd`, with the throttle already sampled

**Decision:** `carscript.gd` calls `acceleration_audio.update(accelerate_input, drivetrain.is_engine_running())` once per physics frame, after `drivetrain.update(...)`. The component reads no `Input` and connects to no input signals.

**Rationale:** `carscript.gd` already reads `accelerate_input` at the top of `_physics_process` and already asks `drivetrain.is_engine_running()` for the ignition branch and the stall check, so this adds one line and no new input read - the same "one sample per frame, one owner" rule the drivetrain change established. `is_action_just_released` would be event-based but would miss a release that happens while the engine is off, and a raw event handler would put key reading in the audio component.

**Alternatives:** `_input()`/`_unhandled_input()` with `is_action_just_released("accelerate")` - fires on the release frame regardless of state, which needs an extra guard anyway and bypasses the single-sample rule; an exported `Drivetrain` reference so the component can poll the engine itself - reaches inside `drivetrain.tscn`, the same coupling D-1 of `add-engine-start-sound-sequence` rejected.

### D-3 Rising and falling edges come from the sampled throttle and one threshold

**Decision:** The component keeps `_throttle_held` (its own latch) and compares the incoming throttle against the exported `throttle_threshold` (`0.05`). A true edge starts the attack track; a false edge plays the release track.

**Rationale:** The lane must react to *edges*, not to the throttle level: a held `W` would otherwise restart the attack every frame. The threshold is above the keyboard's 0/1 noise floor and above `creep_max_throttle` (`0.05`), so a future analogue trigger or gamepad stick behaves sensibly without code changes. Keeping the latch in the component means `carscript.gd` stays unaware of the lane's state.

**Alternatives:** `Input.is_action_just_pressed` inside the component - a second input read and it puts key reading back in the audio layer; no threshold, `throttle > 0.0` - breaks the moment a stick has drift.

### D-4 The loop follows the attack on `finished`, and repeats on the stream and on `finished`

**Decision:** `_ready()` connects `Attack.finished` to `_on_attack_finished()`, which starts the loop only while `_throttle_held`. The loop stream is set to loop by `(stream as AudioStreamMP3).loop = true` in `_ready()` and by `loop=false` -> `loop=true` in `Sounds/car_sounds_acceleration_light_loop.mp3.import`. As a second line of defence, `Loop.finished` is connected to `_on_loop_finished()`, which plays the held track again while `_throttle_held`.

**Rationale:** The `finished` signal fires exactly when the attack file ends, so the loop enters with no hard-coded duration to drift from a replaced file. The loop itself must be a property of the stream - `AudioStreamPlayer` has no loop flag - and setting it in both the `.import` file and at runtime means a reimport with the Loop box unticked cannot silently turn the held sound into a one-shot that leaves silence under a held throttle.

**Rationale for both:** the held track must never fall silent while the accelerator is down. A stream-level loop is gapless, but it depends on the `loop` flag surviving the import and on being set before playback; the engine-side restart cannot be gapless but it always fires. With the flag working, `finished` never emits and the restart is dead code; without it, the lane still repeats instead of stopping after one pass, which is what an audible one-shot loop looks like.

**Alternatives:** a timer with an exported attack duration - drifts from the file and needs two more tunables; manual replay only, no stream loop - every pass has a frame-boundary gap and a click, which is what the fallback is meant to avoid, not the primary mechanism.

### D-5 The release track answers the falling edge from either stage

**Decision:** `_release()` stops both the attack and the loop track and plays the release track. `_begin()` stops the release track first. `_on_attack_finished()` advances only while `_throttle_held`.

**Rationale:** The request says "as soon as W is released, the release plays", with no exception for a short tap; treating the release as answering both stages keeps the lane honest for a quick stab of the throttle, where the attack never finishes. Stopping the release on a new press prevents two tracks overlapping, which is the same rule `play_start_sequence()` follows for the ignition.

**Alternatives:** ignore a release during the attack and let the attack finish - the release sound would land after the key is up and the loop would start for a key that is no longer held; queue the release - adds a state for no audible gain.

### D-6 The lane is gated on `is_engine_running()`, and `stop()` clears the latch

**Decision:** `update()` calls `stop()` while the engine is not running. `stop()` stops all three players and sets `_throttle_held = false`, so a throttle still held when the engine restarts registers as a fresh rising edge.

**Rationale:** An engine that is off or stalled cannot be accelerating, and `carscript.gd` already calls `engine_audio.stop()` on the same condition. Clearing the latch avoids the stale case where the lane stays permanently "held" across a stop and never plays again. `stop()` is idempotent, so the per-frame call while the engine is off costs three no-ops.

**Alternatives:** gate only on the key press - misses stalls; leave the latch alone on stop - the first press after a restart is swallowed; stop the release track on stall only - the release is part of the lane and a stall should silence it too.

### D-7 The lane is exclusive, so the idle loop yields to it

**Decision:** `EngineAudio` gains `set_idle_suppressed(suppressed: bool)` plus `_idle_active`, which records that the start sequence has reached the idle loop. `AccelerationAudio` exposes `is_active()` (true from the attack track until `Release.finished`), and `carscript.gd` sets the flag once per frame from it. A suppressed idle is stopped; an unsuppression plays the idle from its start only if `_idle_active` is set, so a suppression during the crank or ignition stage does not start the idle early.

**Rationale:** Two loops under one hold sounds like a rising engine over a static idle, and the request is explicit that only the acceleration tracks are heard. Passing a flag instead of connecting the two components keeps `AccelerationAudio` from holding a reference to `EngineAudio` and keeps the composition in `carscript.gd`, where every other piece of presentation is wired. Deriving the resume from `is_active()` rather than from a signal means one place decides when the idle comes back, and it comes back after the release track rather than on the release frame.

**Alternatives:** stop the idle on the press and start it on the release frame - ignores the release track, so the idle talks over it; have `AccelerationAudio` hold an exported `EngineAudio` - two audio components coupled to each other, and the wiring would live inside a scene rather than in the car; mute the idle with `volume_db` instead of stopping it - the idle would keep running silently and resume mid-phrase under the release, which sounds like a seam.

**Consequence to accept:** the resume is polled, so the idle starts on the physics frame after the release track ends, not on the audio frame. That is one frame of silence after a release tail, which is inaudible.

### D-8 Non-positional players

**Decision:** The three children are `AudioStreamPlayer`, not `AudioStreamPlayer3D`, matching `EngineAudio`.

**Rationale:** There is one car, the camera follows it, and these are the sounds of the car from the driver's viewpoint; distance attenuation would only make the lane quieter at speed. Positional audio needs a listener setup and mixing, which is a separate decision.

## Risks / Trade-offs

- **A short tap never reaches the loop.** -> Intended: the attack is cut by the release track, which is what the request describes. Shortening the attack file is the tuning lever, not the code.
- **Holding `W` at a standstill plays the acceleration lane although the car barely moves.** -> The lane follows the throttle, which is the input the request names. A speed or wheel-force gate belongs with the hard lane, where the two lanes have to be told apart anyway.
- **The three tracks may be mixed at very different levels.** -> They are plain players with inspectable `volume_db`; the playtest sets them.
- **`_ready()` sets `loop` on the shared imported stream.** -> Only the `Loop` player references that file, and the loop is what the asset is for.
- **The idle stops abruptly when the accelerator goes down.** -> Intended: the attack track is meant to take over, and the drivetrain has no crossfade. A fade would need a second player and a per-frame volume ramp; the playtest decides whether it is worth it.
- **The idle restarts from the top after every release.** -> It is a loop, so any start point is arbitrary; starting from the top is the only predictable choice without a loop point in the idle file.
- **Hard acceleration will duplicate this structure.** -> Accepted on purpose: a second lane with its own scene is cheaper than retrofitting a lane-selection rule into a working first lane.
- **No automated check for audio.** -> The headless load catches parse and scene errors only; the ordering is verified by reading the edge and signal wiring, and the audible result is a manual playtest.
