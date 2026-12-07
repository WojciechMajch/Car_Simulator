# Proposal

## Why

Three acceleration tracks now exist in `Sounds/` - `car_sounds_acceleration_light.mp3`, `car_sounds_acceleration_light_loop.mp3` and `car_sounds_acceleration_light_release.mp3` - but nothing references them, so holding `W` produces no acceleration sound at all. The car also has no notion of an acceleration *type* yet: the request asks for light and hard acceleration, with `W` standing for the light one and hard acceleration to follow in a later change.

## What Changes

- **A light-acceleration sound lane.** Pressing `W` plays the light attack track. When the attack track finishes, the light loop track starts and repeats for as long as `W` is held. Releasing `W` plays the light release track.
- **A new `AccelerationAudio` component** (`scripts/audio/acceleration_audio.gd`, `scripts/audio/acceleration_audio.tscn`) owns the three players and the lane's state. It is updated once per physics frame with the already-sampled throttle and the engine state, so it adds no input read of its own.
- **The attack advances on the player's `finished` signal**, so the timing comes from the file rather than from a duration in code. The loop is enabled on the stream and in the mp3's import settings.
- **The lane is exclusive.** The idle loop stops while an acceleration track sounds, so accelerating is not heard over the idle, and it starts again when the release track finishes.
- **The lane follows the engine.** A stopped or stalled engine silences every acceleration track, and holding `W` through a stop and restart begins a new attack track.
- **Only the light lane is built.** The `accelerate` action (`W`) selects it; hard acceleration, its own sound set and the input that chooses between the two are a later change.

### Not in this change

Hard acceleration (its tracks, its key or modifier, the rule that picks which lane is active), RPM- or load-pitched acceleration sound, crossfading between lanes, acceleration sound in reverse (`S`, which is the throttle in reverse gear), `AudioStreamPlayer3D` spatialisation, buses or a mixer, tyre, wind or road noise, and any change to torque, force, RPM, gearing or the dashboard.

## Capabilities

### New Capabilities

- `audio/acceleration-sounds`: when the light-acceleration attack, loop and release tracks play, how a held throttle moves the lane from attack to loop, when the release track plays, and when the lane is silent.

### Modified Capabilities

None. `audio/engine-sounds` describes the ignition start sequence and is untouched: the two lanes own separate players and never stop each other.

## Impact

- **`scripts/audio/acceleration_audio.gd` (new).** `class_name AccelerationAudio`, `extends Node`; three exported `AudioStreamPlayer` references, an exported `throttle_threshold`, `update(throttle, engine_running)`, `stop()` and `is_active()`, with the loop stream forced to loop in `_ready()` and restarted on its `finished` signal if the loop flag does not hold.
- **`scripts/audio/engine_audio.gd`.** Gains `set_idle_suppressed(suppressed)`, which stops the idle loop while the acceleration lane sounds and starts it again when the lane releases. The crank and ignition tracks and the start sequence are unchanged.
- **`scripts/audio/acceleration_audio.tscn` (new).** Root `AccelerationAudio` with `Attack`, `Loop` and `Release` `AudioStreamPlayer` children, each referencing its mp3 by path.
- **`carscript.gd` (shared script - needs team coordination).** Adds `@export var acceleration_audio: AccelerationAudio`, one `acceleration_audio.update(accelerate_input, drivetrain.is_engine_running())` call after the drivetrain update, and one `engine_audio.set_idle_suppressed(acceleration_audio.is_active())` call after it. It reuses the throttle value already sampled at the top of `_physics_process`; no new input action, no drivetrain call and no force or dashboard line changes.
- **`main.tscn`.** One `ext_resource` for the audio scene, one `AccelerationAudio` instance under `Car`, and the `acceleration_audio` node path on the `Car` node. Minimal edits; no `uid=` or existing `ext_resource` IDs change.
- **`Sounds/car_sounds_acceleration_light_loop.mp3.import`.** `loop=false` becomes `loop=true` so the editor and an export both carry the loop.
- **`scripts/vehicle/*` and `audio/engine-sounds`.** Unchanged. The drivetrain stays free of presentation code and the ignition sequence behaves as before.
- **Preserved behaviour.** Ignition toggle and start sequence, engine start/stall, the single `apply_central_force` call, resistance, braking, clutch, shifting, steering, camera and the three dashboard labels.
