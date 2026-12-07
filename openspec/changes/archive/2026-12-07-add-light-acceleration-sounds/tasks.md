# Tasks

Every step below leaves the project loadable. The audio component lands and is wired into the scene before `carscript.gd` calls it, so no step leaves a null reference being used.

Headless load check used throughout: `godot --headless --quit --path . 2>&1 | tee /tmp/godot-load.log` - the task passes only if the exit status is 0 and the log contains no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

**Note for this environment:** `godot` is not on `PATH` here (`command -v godot godot4 Godot` finds nothing), as in the previous audio change. Every task that would run the headless load is marked as not run rather than assumed to pass, and the user has to run it in the editor or on a machine where Godot is on `PATH`.

## 1. Inspect and record the baseline

- [x] 1.1 Re-read `carscript.gd` and confirm the throttle path: `accelerate_input` is sampled once at the top of `_physics_process` and passed to `drivetrain.update(...)` on the next lines; there is no other reader. Verify with `grep -n "accelerate_input" carscript.gd` showing the sample and the `update` call.
- [x] 1.2 Confirm the `accelerate` action is the `W` key with deadzone `0.2` and that no acceleration sound was referenced anywhere: `grep -n "^accelerate=" -A 4 project.godot` and `grep -rn "acceleration_light" --include=*.gd --include=*.tscn .` returning nothing before this change.
- [x] 1.3 Record the three tracks and their import state: `ls Sounds` shows `car_sounds_acceleration_light.mp3`, `car_sounds_acceleration_light_loop.mp3` and `car_sounds_acceleration_light_release.mp3`, each with an `.import` file and `loop=false`, so the held track needs the loop flag turned on.

## 2. Add the `AccelerationAudio` component

- [x] 2.1 Create `scripts/audio/acceleration_audio.gd` (`class_name AccelerationAudio`, `extends Node`) with typed exports `attack_player`, `loop_player`, `release_player`, an exported `throttle_threshold`, `update(throttle, engine_running)`, `stop()` and a `push_error` when a player is unassigned. Verify `grep -n "class_name AccelerationAudio" scripts/audio/acceleration_audio.gd` returns one line and the file reads with every player null-checked.
- [x] 2.2 Create `scripts/audio/acceleration_audio.tscn` with the `AccelerationAudio` root, `node_paths=PackedStringArray("attack_player", "loop_player", "release_player")` and three `AudioStreamPlayer` children named `Attack`, `Loop` and `Release`, each with its mp3 as an `ext_resource`. Verify all three `ext_resource` paths exist and the node paths match the child names exactly.
- [x] 2.3 Drive the lane from edges instead of a level: `update()` compares the throttle with `throttle_threshold` and keeps `_throttle_held`, calling `_begin()` on the rising edge and `_release()` on the falling edge. Verify by reading that neither branch can run twice for the same input and that no `Input` call appears in the file (`grep -n "Input\." scripts/audio/acceleration_audio.gd` returns nothing).
- [x] 2.4 Advance attack -> loop on the player's `finished` signal, guarded by `_throttle_held`, so a release cannot start the loop and a missing attack stream falls straight through to the loop. Verify `_on_attack_finished()` tests the latch and `_play_attack()` branches on `stream == null`.
- [x] 2.5 Make the held track loop: set `(loop_player.stream as AudioStreamMP3).loop = true` in `_ready()` and change `loop=false` to `loop=true` in `Sounds/car_sounds_acceleration_light_loop.mp3.import`. Verify with `grep -n "loop" scripts/audio/acceleration_audio.gd Sounds/car_sounds_acceleration_light_loop.mp3.import`.
- [x] 2.6 Answer the falling edge from either stage: `_release()` stops the attack and the loop track before playing the release, `_begin()` stops the release first, and a missing release stream leaves the lane silent rather than leaving the loop playing. Verify by reading the three functions in order.

## 3. Wire it into the car

- [x] 3.1 Instance `AccelerationAudio` under `Car` in `main.tscn` (one new `ext_resource`, one node line), add `@export var acceleration_audio: AccelerationAudio` to `carscript.gd`, and add `"acceleration_audio"` to the `Car` node's `node_paths` with `acceleration_audio = NodePath("AccelerationAudio")`. Minimal edits: no reformatting, no `uid=` or existing `ext_resource` ID changes. Verify with `grep -n "acceleration_audio\|AccelerationAudio\|1_acl" main.tscn carscript.gd` and by checking the node path resolves to the new instance.
- [x] 3.2 Update the lane once per physics frame from the sampled throttle, after `drivetrain.update(...)`: `acceleration_audio.update(accelerate_input, drivetrain.is_engine_running())`. Verify `grep -n "acceleration_audio.update" carscript.gd` returns exactly one line and that it sits after the `drivetrain.update` call and after the stall check.
- [x] 3.3 Confirm no other input read was added: `grep -c "get_action_strength" carscript.gd` still returns 4 (accelerate, reverse, clutch, brake) and `grep -n "_input" carscript.gd` returns nothing.

## 4. Verification

- [x] 4.1 Confirm every new reference resolves: `res://scripts/audio/acceleration_audio.tscn` and the three `res://Sounds/car_sounds_acceleration_light*.mp3` paths exist, `AccelerationAudio` is the declared `class_name`, and the child node names match the exported node paths.
- [x] 4.2 Confirm the ignition lane was not touched and no driving behaviour changed: `scripts/audio/engine_audio.gd` and `scripts/audio/engine_audio.tscn` are unmodified by this change, `grep -c "apply_central_force" carscript.gd` still returns 1, and `scripts/vehicle/*` is unmodified.
- [ ] 4.3 Run the headless load check and confirm exit status 0 with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines. **Not run: `godot` is not on `PATH` in this environment.** Run `godot --headless --quit --path .` from the project root (or open the project) so the new scene parses.

## 5. Manual playtest - needs manual playtest

The agent cannot hear the game. Report these, do not tick them on the agent's word.

1. Start the engine, hold `W`: the light attack track must play from its start, the loop must take over when it ends, and the loop must keep repeating for as long as `W` is held.
2. Release `W` after a second or two: the loop must stop immediately and the release track must play.
3. Tap `W` briefly and release before the attack ends: the attack must be cut and the release must play, with no loop track afterwards.
4. Press `W` again while the release track is still playing: the release must stop and the attack must start from its beginning.
5. Switch the engine off with `I` while the loop plays: every acceleration track must stop, and `W` must produce nothing until the engine is running again.
6. Stall the engine while the loop plays (dump the clutch in a tall gear at walking pace): the loop must stop without releasing `W`.
7. Hold `W`, stop the engine and restart it: a new attack track must play rather than silence.
8. Keep the engine idling with `W` up: no acceleration track, idle loop only, and no gap in the idle loop when the acceleration lane stops.
9. Check the balance between the light attack, the loop and the release, and between the acceleration lane and the idle loop. Adjust `volume_db` on the `Attack`, `Loop` and `Release` players and report the values that felt right.
10. Confirm nothing else regressed: starting sounds, starting, stalling, clutch bite, shifting, pedal braking, steering, camera and the three dashboard labels.

## 6. Wrap up

- [x] 6.1 Report honestly which items were verified (file wiring, greps, re-reads) and which need the playtest above, using "implemented, needs playtest" for anything audible. State that the headless load could not be run here.
- [ ] 6.2 Apply the `volume_db` values from 5.9 to the players in `acceleration_audio.tscn`, then re-run the headless load and the playtest. Needs manual playtest: the values come from the user's ears.
- [ ] 6.3 When the hard-acceleration lane is built, revisit D-1 and D-8 of `design.md`: the second lane should be a sibling scene, and the rule that chooses between the two lanes belongs in `carscript.gd` beside the throttle sample.

## 7. Adjustments after the first listen

Three corrections were asked for after the lane landed: the idle loop was still audible under acceleration, the held loop looked like it played once instead of repeating, and the idle had to come back when the release track ended.

- [x] 7.1 Silence the idle loop while the lane sounds: `EngineAudio` gains `_idle_active` and `set_idle_suppressed(suppressed)`, which stops the idle and restarts it only once the start sequence has reached the idle stage; `AccelerationAudio` gains `is_active()`, true from the attack track until the release track ends; `carscript.gd` calls `engine_audio.set_idle_suppressed(acceleration_audio.is_active())` after the lane update. Verify `grep -n "set_idle_suppressed\|is_active" carscript.gd` shows both calls and that `_play_idle()` respects `_idle_suppressed`.
- [x] 7.2 Make the held track repeat without relying on the import flag alone: `_ready()` also connects `Loop.finished` to `_on_loop_finished()`, which plays the loop again while `_throttle_held`. Verify by reading that the restart is guarded by the latch, so a release cannot resurrect the loop.
- [x] 7.3 Resume the idle when the release track finishes rather than on the release frame: `Release.finished` clears `_lane_active`, so the next frame's `set_idle_suppressed(false)` starts the idle. Verify by reading `_on_release_finished()` and the missing-release-stream branch of `_release()`, which clears the flag immediately so a missing release file cannot hold the idle down forever.
- [ ] 7.6 Hand over the lane-selection requirement: `add-hard-acceleration-mode` replaces "Only light acceleration exists, and the sounds are presentation only" with a requirement that the selected acceleration mode chooses the lane, and adds `selected` to `update()`. Archive that change before this one, or sync them in that order, so the superseded requirement does not come back.
- [x] 7.5 Harden the lane against `finished` from a stop: `_begin()` stops the release player before it claims `_lane_active`, and `_on_release_finished()` ignores the signal while the release player is still playing. Stopping a player may emit `finished`, and either order bug would either hand the idle loop back under the attack track or end the lane early. Verify by reading both functions.
- [x] 7.4 Confirm the crank and ignition tracks are untouched by the suppression: `_play_crank()` and `_play_ignition()` do not read `_idle_suppressed`, and a held accelerator during the start sequence only delays the idle. Verify by reading those two functions.

### Needs manual playtest

11. With the engine idling, hold `W`: the idle loop must stop and only the attack track, then the loop, must be heard - no idle under them.
12. Keep `W` held for several times the loop track's length: the loop must repeat continuously with no silence between passes.
13. Release `W`: the release track must play with no idle under it, and the idle loop must come back as soon as it finishes.
14. Tap `W` and release during the attack: the release track must play alone, and the idle must return afterwards.
15. Accelerate, then stall the engine without releasing `W`: all sound must stop, and the idle must not come back on the dead engine.
