# Tasks

Every step below leaves the project loadable. The audio component lands and is wired into the scene before `carscript.gd` calls it, so no step leaves a null reference being used.

Headless load check used throughout: `godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` - the task passes only if the exit status is 0 and the log contains no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

**Note for this environment:** `godot` is not on `PATH` here (`which godot` finds nothing), unlike the earlier changes in this repository. Every task that would run the headless load is marked as not run rather than assumed to pass, and the user has to run it in the editor or on a machine where Godot is on `PATH`.

## 1. Inspect and record the baseline

- [x] 1.1 Re-read `carscript.gd`, `main.tscn`, `scripts/vehicle/drivetrain.tscn` and `scripts/vehicle/engine.gd` and record: the ignition press is one line in `_physics_process` (`is_action_just_pressed("engine_start_stop")` -> `drivetrain.toggle_engine()`); the engine enters `running` on that frame; a stall is raised inside `drivetrain.update()`; `carscript.gd` owns the presentation nodes (wheels, dashboard, camera). Verify with `grep -n "engine_start_stop\|toggle_engine" carscript.gd` and `grep -n "engine_started\|engine_stopped" scripts/vehicle/engine.gd`.
- [x] 1.2 Confirm there is no audio anywhere yet: `grep -ri "audiostream" --include=*.gd --include=*.tscn .` returns nothing and `project.godot` has no `[audio]` section.
- [x] 1.3 Record the three tracks and their import state: `ls Sounds` shows `car_sounds_crank.mp3`, `car_sounds_Ignition.mp3`, `car_sounds_idle.mp3`; `car_sounds_idle.mp3.import` and `car_sounds_Ignition.mp3.import` exist with `loop=false`; `car_sounds_crank.mp3` has no `.import` yet, so Godot imports it on the first load.

## 2. Add the `EngineAudio` component

- [x] 2.1 Create `scripts/audio/engine_audio.gd` (`class_name EngineAudio`, `extends Node`) with typed exports `crank_player`, `ignition_player`, `idle_player`, the `play_start_sequence()` / `stop()` API, a `_sequence_active` latch and a `push_error` when a player is unassigned. Verify the file re-reads with every player null-checked and `grep -n "class_name EngineAudio" scripts/audio/engine_audio.gd` returning one line.
- [x] 2.2 Create `scripts/audio/engine_audio.tscn` with the `EngineAudio` root, `node_paths=PackedStringArray("crank_player", "ignition_player", "idle_player")` and three `AudioStreamPlayer` children named `Crank`, `Ignition` and `Idle`, each with its mp3 assigned as an `ext_resource`. Verify all three `ext_resource` paths exist and the node paths match the child names exactly.
- [x] 2.3 Advance the sequence from the players' `finished` signals, guarded by `_sequence_active` so a stop cancels the rest of the sequence. Verify by reading: `stop()` clears the latch before stopping the players, `_on_crank_finished()` and `_on_ignition_finished()` both test it, and no duration or timer appears in the file (`grep -n "Timer\|_process\|duration" scripts/audio/engine_audio.gd` returns nothing).
- [x] 2.4 Make the idle track loop: set `(idle_player.stream as AudioStreamMP3).loop = true` in `_ready()` and change `loop=false` to `loop=true` in `Sounds/car_sounds_idle.mp3.import`. Verify with `grep -n "loop" scripts/audio/engine_audio.gd Sounds/car_sounds_idle.mp3.import`.
- [x] 2.5 Treat a missing stream as a finished stage, so a blank or unassigned track advances the sequence instead of ending in silence. Verify by reading `_play_crank()` and `_play_ignition()`: both branch on `stream == null` before `play()`.

## 3. Wire it into the car

- [x] 3.1 Instance `EngineAudio` under `Car` in `main.tscn` (one new `ext_resource`, one node line), add `@export var engine_audio: EngineAudio` to `carscript.gd`, and add `"engine_audio"` to the `Car` node's `node_paths` with `engine_audio = NodePath("EngineAudio")`. Minimal edits: no reformatting, no `uid=` or existing `ext_resource` ID changes. Verify with `grep -n "engine_audio\|engine-audio\|1_aud" main.tscn carscript.gd` and by checking the node path resolves to the new instance.
- [x] 3.2 Start the sequence from the ignition press: after `drivetrain.toggle_engine()`, call `play_start_sequence()` when `drivetrain.is_engine_running()` is true and `stop()` when it is not. Verify by reading the branch: one press has exactly one of the two calls, and neither is reachable outside the `just_pressed` block.
- [x] 3.3 Silence the tracks when the engine stops without the key: after `drivetrain.update(...)`, call `engine_audio.stop()` while `drivetrain.is_engine_running()` is false. Verify `grep -n "is_engine_running" carscript.gd` shows the ignition branch and the post-update stall check, and that the stall check is after `drivetrain.update`.

## 4. Verification

- [x] 4.1 Confirm every new reference resolves: `res://scripts/audio/engine_audio.tscn` and the three `res://Sounds/*.mp3` paths exist, `EngineAudio` is the declared `class_name`, and the child node names match the exported node paths.
- [x] 4.2 Confirm no drivetrain or driving behaviour was touched: `git diff --stat` shows only `carscript.gd`, `main.tscn`, the new `scripts/audio/` files, `Sounds/car_sounds_idle.mp3.import` and the change artifacts; `grep -c "apply_central_force" carscript.gd` still returns 1, and `scripts/vehicle/*` is unmodified.
- [ ] 4.3 Run the headless load check and confirm exit status 0 with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines. **Not run: `godot` is not on `PATH` in this environment.** Run `godot --headless --quit --path .` from the project root (or open the project) so the new scene parses and `car_sounds_crank.mp3` gets imported.

## 5. Manual playtest - needs manual playtest

The agent cannot hear the game. Report these, do not tick them on the agent's word.

1. Load `main.tscn` with the engine off and press `I` once: the crank track must play from its start, then the ignition track, then the idle loop, in that order and with no overlap or gap.
2. Keep the scene open for at least twice the idle track's length: the idle loop must repeat with no silence at the seam.
3. Press `I` again while the engine is running: every sound must stop immediately.
4. Press `I` to start, then press `I` again during the crank or ignition track: the sound must stop and must not continue to the next track.
5. Start the engine, drive off, then stall it (dump the clutch in a tall gear at walking pace): the idle loop must stop when the engine stalls, without pressing `I`.
6. Start the engine a second time after a stop: the crank track must play again from its start.
7. Check the balance: the idle loop must not drown the crank and ignition tracks. Adjust `volume_db` on the `Crank`, `Ignition` and `Idle` players and report the values that felt right, so they can be set as defaults.
8. Confirm nothing else regressed: starting, stalling, clutch bite, shifting, pedal braking, steering, camera and the three dashboard labels.
9. Press `I` to switch a running engine off: the shut-down track must play once and be heard to its end, with no idle loop underneath and no repeat while the engine stays off.
10. Stall the engine (clutch dump in a tall gear): the same shut-down track must play without touching `I`.
11. Press `I` to switch off, then press `I` again immediately while the shut-down track is still sounding: it must cut and the crank track must start.
12. Check the balance: the shut-down track must be comparable in level to the crank and ignition tracks. Adjust its `volume_db` and report the value.

## 6. Wrap up

- [x] 6.1 Report honestly which items were verified (file wiring, greps, re-reads) and which need the playtest above, using "implemented, needs playtest" for anything audible. State that the headless load could not be run here.
- [ ] 6.2 Apply the `volume_db` values from 5.7 to the players in `engine_audio.tscn`, then re-run the headless load and the playtest. Needs manual playtest: the values come from the user's ears.
- [x] 6.5 Follow-up: `Sounds/car_sounds_engine_stop.mp3` now plays on every engine shutdown, key-off or stall. `EngineAudio` gained a `Stop` player, `play_stop_sound()` and a four-player configured check; `carscript.gd` gained `_engine_was_running` and fires the sound on the running-to-off change after `drivetrain.update(...)`. `stop()` deliberately does not stop the new player (it runs every frame while the engine is off) and `play_start_sequence()` does. Verify with `grep -n "play_stop_sound\|stop_player\|_engine_was_running" carscript.gd scripts/audio/engine_audio.gd scripts/audio/engine_audio.tscn`. **Not run: `godot` is not on `PATH`, so the new mp3 is not imported here.**
- [x] 6.4 Follow-up from `add-light-acceleration-sounds`: the idle loop now yields to the acceleration lane. `EngineAudio` gained `set_idle_suppressed()`, `_idle_active` and the `_play_idle()` guard, and `stop()` clears `_idle_active`. The crank and ignition tracks and the sequence itself are unchanged. Verify `grep -n "_idle_suppressed\|_idle_active" scripts/audio/engine_audio.gd` shows the guard, the resume and the two clears.
