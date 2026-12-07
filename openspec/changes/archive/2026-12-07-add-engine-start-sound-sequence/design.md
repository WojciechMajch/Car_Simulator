# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Current ignition path.** `carscript.gd` samples input once per physics frame. `Input.is_action_just_pressed("engine_start_stop")` calls `drivetrain.toggle_engine()`, which calls `CarEngine.toggle_running()`. `set_running()` emits `engine_started` or `engine_stopped` and the engine is usable on the same frame. There is no starter or cranking state: the project's earlier changes deliberately left one out.

**Current audio.** There is none. `grep -ri "audiostream" --include=*.gd --include=*.tscn` returns nothing, `project.godot` has no `[audio]` section, and the three tracks in `Sounds/` are imported or importable but unreferenced. `car_sounds_idle.mp3.import` and `car_sounds_Ignition.mp3.import` exist with `loop=false`; `car_sounds_crank.mp3` has no `.import` yet and is imported by Godot's first load after this change.

**Where the engine can stop.** Two paths: the key (`toggle_engine()`), and a stall, which `CarEngine._update_stall()` raises from inside `drivetrain.update()`. A stall is reported by `drivetrain.is_stalled()`, and both paths leave `drivetrain.is_engine_running()` false.

**Structure conventions.** One system per script under `scripts/<system>/`, `class_name` for anything another script references, components wired by `@export` node paths assigned in the scene (as `Drivetrain` does with `engine`, `clutch` and `transmission`), and presentation kept out of the drivetrain. `carscript.gd` already owns the wheels, the dashboard and the camera, so it is the presentation boundary.

**Constraints.** Preserve every export and input action name; do not touch force, RPM, gearing, the HUD or the drivetrain scripts; make minimal `.tscn` edits with no `uid=` or `ext_resource` ID changes.

## Goals / Non-Goals

**Goals:**

- One ignition press yields crank, then ignition, then a looping idle, in that order.
- The sequence is timed by the sound files themselves, so replacing a file re-times the sequence with no code change.
- Switching the engine off, or stalling it, silences whatever is playing.
- No drivetrain behaviour changes at all.

**Non-Goals (design level):**

- No starter model: the engine still runs from the frame the key is pressed.
- No dynamic engine sound: no RPM-pitched idle, no load modulation, no gear whine.
- No positional audio, buses or mixer work.
- No new input action and no HUD indicator for sound.

## Decisions

### D-1 `EngineAudio` is a presentation component owned by `carscript.gd`

**Decision:** `scripts/audio/engine_audio.gd` (`class_name EngineAudio`, `extends Node`) owns the three players and the sequence, exposes `play_start_sequence()` and `stop()`, and is referenced from `carscript.gd` as `@export var engine_audio: EngineAudio`. The instance lives next to `Drivetrain` under `Car`, and its three `AudioStreamPlayer` children are `Crank`, `Ignition` and `Idle`.

**Rationale:** The drivetrain's job ends at torque and force; sounds are presentation, and mixing them into `Drivetrain` would put an `AudioStreamPlayer` in a component the physics changes keep editing. `carscript.gd` already owns the other presentation nodes (wheel visuals, dashboard, camera) and already reads the ignition input, so it is the natural caller. Wiring by `@export` node path follows the existing `Drivetrain` pattern instead of adding hard-coded `$".."` paths.

**Alternatives:** put the players on `Drivetrain` - wrong layer, and it makes the drivetrain scene depend on `Sounds/`; connect `EngineAudio` to `engine_started` / `engine_stopped` with an exported `CarEngine` reference - event-driven, but `carscript.gd` has no engine reference today and adding an export that reaches inside `drivetrain.tscn` couples the audio to the drivetrain's internal node names; connect to `Drivetrain` signals - would need signals the drivetrain does not currently emit for ignition.

### D-2 Each stage advances on `AudioStreamPlayer.finished`

**Decision:** `_ready()` connects `Crank.finished` and `Ignition.finished` to the next stage. `_sequence_active` records that a start is in progress; `stop()` clears it, so a late `finished` signal from a stopped player cannot start the next track.

**Rationale:** The `finished` signal fires exactly when the track's audio ends, including after the import has been regenerated, and it costs no per-frame polling. Exported durations and a timer would drift from the files the moment one is replaced, which is precisely how these three tracks arrived.

**Alternatives:** one exported `crank_duration` / `ignition_duration` and a timer - drifts, needs two more tunables and a `_process`; `await` on `finished` in a coroutine - harder to cancel on a key-off and leaves a suspended function if the node is removed; checking `playing` each frame - needs a `_process` and reacts a frame late.

### D-3 The engine still starts on the ignition press; the crank track is not a starter

**Decision:** `drivetrain.toggle_engine()` runs before the audio call, unchanged. Audio starts from the same key press and plays over an already-running engine.

**Rationale:** The request is about the sound order. Making the engine wait for the crank track would be a starter model (`OFF -> CRANKING -> RUNNING` per the drivetrain skill): it changes when torque appears, would need a cranking RPM, a crank duration that agrees with the file, and every existing ignition expectation re-checked. None of that was asked for, and the project's own history names starter logic as its own change.

**Consequence to accept:** for the length of the crank and ignition tracks the engine is already idling and the RPM needle already reads idle. If the user wants the needle to wait for the crank, the follow-up is a cranking state in `CarEngine`, not a change to the audio node.

**Alternatives:** delay `set_running(true)` until the idle track starts - the car cannot be driven until the sounds finish, a key-off mid-sequence leaves the engine off with audio pending, and it breaks "the ignition toggles the engine".

### D-4 The audio follows `is_engine_running()`, so a stall silences it

**Decision:** In `_physics_process`, after `drivetrain.update(...)`, `if not drivetrain.is_engine_running(): engine_audio.stop()`. The ignition branch does the same in its `else`.

**Rationale:** Stalling exists today and can happen at any moment, including during the sequence. Without the check the idle loop would keep running on a dead engine until the next key press. `is_engine_running()` is already the single source of truth `carscript.gd` uses elsewhere and needs no new reference. `stop()` is idempotent, so calling it every frame while the engine is off is harmless.

**Alternatives:** only react to the key - misses stalls; connect `engine_stalled` - needs an engine reference `carscript.gd` does not have; compare against a cached previous state - an extra field for no behavioural difference.

### D-5 The idle loop is set on the stream, and in the import settings

**Decision:** `_ready()` sets `(idle_player.stream as AudioStreamMP3).loop = true` when the stream is an mp3, and `Sounds/car_sounds_idle.mp3.import` changes `loop=false` to `loop=true`.

**Rationale:** `AudioStreamPlayer` has no loop property; looping lives on the stream, and the mp3's flag is written by the importer from the `.import` file. Setting it in both places means the editor shows the intended setting and a reimport with a defaulted Loop tick cannot silently turn the loop back into a one-shot. The code assignment also covers running without a reimport.

**Alternatives:** import flag only - one editor reimport with the box unticked silently breaks the loop; code only - works, but leaves the imported asset described as a one-shot, which misleads anyone previewing it.

### D-6 Non-positional players

**Decision:** The three children are `AudioStreamPlayer`, not `AudioStreamPlayer3D`.

**Rationale:** There is one car, the camera follows it, and the sounds are engine sounds heard from the driver's viewpoint; distance attenuation would only make the start sequence quieter at speed. Positional audio is a separate decision that would need a listener setup and mixing.

### D-7 The shut-down track is an edge, not a state

**Decision:** `EngineAudio` gains a fourth player, `Stop`, and `play_stop_sound()`. `carscript.gd` keeps `_engine_was_running` and calls it on the frame the state changes from running to off, before the value is updated. The stop track is not stopped by `stop()`, which runs every frame while the engine is off, but `play_start_sequence()` does stop it.

**Rationale:** The engine stops in two places - the key, and `CarEngine._update_stall()` inside `drivetrain.update()` - and both leave `is_engine_running()` false. Detecting the change of that one value after the drivetrain update catches both without a new engine reference, a new signal or two call sites that could drift apart. The track must be a one-shot fired on the change: `stop()` is already called every frame while the engine is off, so playing from inside it would restart the sound every frame.

**Alternatives:** connect to `CarEngine.engine_stopped` - exact, but `carscript.gd` has no engine reference and reaching one means exporting a node inside `drivetrain.tscn`; emit a `Drivetrain` signal - adds a signal to the drivetrain for presentation; play from both the key branch and the stall branch - two call sites for one sound, and the stall branch is a per-frame state test that would need its own latch anyway.

**Consequence to accept:** for one frame after a key-off, `_engine_was_running` is stale. Nothing reads it except this check, and the sound is triggered on the same frame the engine stops.

## Risks / Trade-offs

- **The idle loop starts a few seconds after the engine does.** -> Accepted in D-3 and stated in the spec's "sounds do not change drivetrain behaviour". The fix is a starter state, which is its own change.
- **The three tracks may be mixed at very different levels.** -> The players are plain `AudioStreamPlayer`s with inspectable `volume_db`; the playtest sets them. No normalisation is done in code.
- **The crank and ignition files' lengths decide how long the engine is silent before the idle loop.** -> Signal-driven, so the sequence always matches the files; if a track is long, shortening the file is the fix, not the code.
- **A key press during the sequence restarts the crank.** -> `play_start_sequence()` calls `stop()` first, so tracks never overlap; restarting from the crank is the honest response to a second press.
- **`reset()` at runtime sets `loop` on the shared imported stream.** -> Only this player references it, and the loop is what the asset is for; no other audio exists to be affected.
- **No automated check for audio.** -> There is no headless way to hear the sequence; the headless load only catches parse and scene errors. The ordering is verified by reading the signal wiring, and the audible result is a manual playtest.
