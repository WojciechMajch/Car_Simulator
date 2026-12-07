class_name AccelerationAudio
extends Node
## Light-acceleration sound lane: attack track, held loop and release track.
##
## Pressing the accelerator plays the attack track. When that track finishes the
## loop track takes over and repeats for as long as the accelerator is held.
## Releasing plays the release track. Each stage is driven by the sampled
## throttle and the players' own `finished` signals, so replacing a file re-times
## the lane with no change here.
##
## The lane is exclusive: `is_active()` is true from the attack track until the
## release track ends, and the caller silences the idle loop for that whole time.
##
## One instance is one acceleration mode's lane: the scene holds the tracks and
## the caller tells `update()` whether that mode is the selected one, so the light
## and hard lanes share this script and only the scene differs.
##
## Only the `accelerate` input drives a lane, and only while the engine runs and
## the lane is selected: a stopped engine, a stall or the other mode silences
## every track.
##
## Driven by carscript.gd, which owns the throttle input.

@export var attack_player: AudioStreamPlayer
@export var loop_player: AudioStreamPlayer
@export var release_player: AudioStreamPlayer
## Throttle above this counts as pressed. The keyboard action reports 0 or 1, so
## the value only has to sit above noise; it is also above the drivetrain's
## idle-creep band (`creep_max_throttle`, 0.05).
@export var throttle_threshold: float = 0.05

## True while the throttle is held and the lane is meant to sound, so a late
## `finished` from the attack track cannot start the loop after a release.
var _throttle_held: bool = false
## True from the attack track until the release track ends, so the caller can
## silence the idle loop for exactly as long as this lane sounds.
var _lane_active: bool = false
var _is_configured: bool = true


func _ready() -> void:
	_is_configured = attack_player != null and loop_player != null and release_player != null

	if not _is_configured:
		push_error("AccelerationAudio: attack, loop and release players must all be assigned.")
		return

	attack_player.finished.connect(_on_attack_finished)
	loop_player.finished.connect(_on_loop_finished)
	release_player.finished.connect(_on_release_finished)
	_loop_held_stream()


## Called once per physics frame with the sampled throttle, whether the engine is
## running and whether this lane's acceleration mode is the selected one. Rising
## and falling edges of the throttle drive the lane, and a lane that is not
## selected is silenced and forgets the throttle, so selecting it mid-hold starts
## its attack track.
func update(throttle: float, engine_running: bool, selected: bool) -> void:
	if not _is_configured:
		return

	if not engine_running or not selected:
		stop()
		return

	var held: bool = throttle > throttle_threshold

	if held and not _throttle_held:
		_throttle_held = true
		_begin()
	elif not held and _throttle_held:
		_throttle_held = false
		_release()


## True while the lane is sounding: the attack track, the held loop or the
## release track. The caller uses it to silence the idle loop.
func is_active() -> bool:
	return _lane_active


## Silences every acceleration track and forgets the throttle state, so holding
## the accelerator through a stop and a restart starts a fresh attack track.
func stop() -> void:
	_throttle_held = false
	_lane_active = false

	if not _is_configured:
		return

	attack_player.stop()
	loop_player.stop()
	release_player.stop()


func _begin() -> void:
	# Clear the release track before claiming the lane: stopping a player can emit
	# `finished`, and a late release signal must not end the lane we just started
	# (that would hand the idle loop back under the attack track).
	release_player.stop()
	_lane_active = true
	_play_attack()


## The release track answers the falling edge wherever the lane is, so releasing
## during the attack track skips the loop and goes straight to the release.
func _release() -> void:
	attack_player.stop()
	loop_player.stop()

	if release_player.stream == null:
		_lane_active = false
		return

	release_player.play()


func _on_attack_finished() -> void:
	if _throttle_held:
		_play_loop()


## The held track must keep repeating while the accelerator is down. The stream
## loops on its own, so this normally never fires; restarting here covers a
## stream whose loop flag did not survive an import, and keeps the lane from
## falling silent under a held key.
func _on_loop_finished() -> void:
	if _throttle_held:
		loop_player.play()


## The lane is done with the release track, so the caller can bring the idle loop
## back. Guarded on the release player actually being finished, so a `finished`
## from stopping the player early cannot end the lane under an active attack.
func _on_release_finished() -> void:
	if release_player.playing:
		return

	_lane_active = false


## A stage with no stream is skipped, so a missing track cannot leave the lane
## silent while the throttle is held.
func _play_attack() -> void:
	if attack_player.stream == null:
		_play_loop()
		return

	attack_player.play()


func _play_loop() -> void:
	if loop_player.stream == null:
		return

	loop_player.play()


## The held track must loop for as long as the accelerator is held. The player
## has no loop of its own, so the flag lives on the stream; it is also set in the
## mp3's import settings, and setting it here keeps the loop working even when a
## reimport leaves the Loop box unticked.
func _loop_held_stream() -> void:
	var stream: AudioStream = loop_player.stream

	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
