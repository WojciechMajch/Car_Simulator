class_name EngineAudio
extends Node
## Engine start-up sound sequence and the running idle loop.
##
## Pressing the ignition key plays the crank track. When that track finishes the
## ignition track plays, and when that finishes the idle track starts and loops
## for as long as the engine runs. Each stage advances on the player's own
## `finished` signal, so the timing comes from the sound files and replacing one
## re-times the sequence with no change here.
##
## The idle loop yields to the acceleration lane: `set_idle_suppressed()` stops
## it while that lane sounds, and it starts again when the lane is released. The
## suppression is a flag rather than a stop, so an idle suppressed during a start
## sequence still begins when the sequence completes.
##
## The sequence is presentation only: the drivetrain starts the engine on the
## frame the key is pressed, as it did before sounds existed. The caller stops
## the sequence when the engine leaves the running state, which covers a key-off
## during the crank or ignition track as well as a stall.
##
## Shutting down is one short one-shot track rather than a sequence: the caller
## plays it once per shutdown, so a key-off and a stall sound the same. It is
## deliberately left out of stop(), which runs every frame while the engine is
## off and would cut the very sound it should let finish.
##
## Driven by carscript.gd, which owns the ignition input.

@export var crank_player: AudioStreamPlayer
@export var ignition_player: AudioStreamPlayer
@export var idle_player: AudioStreamPlayer
@export var stop_player: AudioStreamPlayer

## True from the ignition press until the idle track takes over, so a stop in
## the middle of the sequence cannot start the next track.
var _sequence_active: bool = false
## True while the idle loop is the engine's sound, so an unsuppression only
## resumes it when the start sequence has actually reached it.
var _idle_active: bool = false
var _idle_suppressed: bool = false
var _is_configured: bool = true


func _ready() -> void:
	_is_configured = (
		crank_player != null
		and ignition_player != null
		and idle_player != null
		and stop_player != null
	)

	if not _is_configured:
		push_error("EngineAudio: crank, ignition, idle and stop players must all be assigned.")
		return

	crank_player.finished.connect(_on_crank_finished)
	ignition_player.finished.connect(_on_ignition_finished)
	_loop_idle_stream()


## Plays crank -> ignition -> idle from the start, cancelling anything already
## playing so two presses cannot overlap. A shutdown track still sounding is cut
## too: the engine is restarting, so its stopping sound no longer applies.
func play_start_sequence() -> void:
	if not _is_configured:
		return

	stop()
	stop_player.stop()
	_sequence_active = true
	_play_crank()


## Plays the engine shutting down, once per shutdown. The caller fires this on
## the change from running to off, so it covers a key-off and a stall alike; a
## missing stream is treated as an absent sound rather than an error, because
## the other tracks already carry the presentation.
func play_stop_sound() -> void:
	if not _is_configured or stop_player.stream == null:
		return

	stop_player.play()


## Silences the start-up tracks and abandons a sequence in progress. The shut-down
## track is left alone: the caller stops that one when the engine restarts.
func stop() -> void:
	_sequence_active = false
	_idle_active = false

	if not _is_configured:
		return

	crank_player.stop()
	ignition_player.stop()
	idle_player.stop()


## Silences the idle loop while another lane sounds, and starts it again when
## that lane releases. Idempotent, so the caller can set it every frame.
func set_idle_suppressed(suppressed: bool) -> void:
	if not _is_configured or suppressed == _idle_suppressed:
		return

	_idle_suppressed = suppressed

	if suppressed:
		idle_player.stop()
	elif _idle_active and idle_player.stream != null:
		idle_player.play()


func _on_crank_finished() -> void:
	if _sequence_active:
		_play_ignition()


func _on_ignition_finished() -> void:
	if _sequence_active:
		_play_idle()


## A stage with no stream is treated as already finished, so a missing track
## cannot strand the sequence on silence.
func _play_crank() -> void:
	if crank_player.stream == null:
		_play_ignition()
		return

	crank_player.play()


func _play_ignition() -> void:
	if ignition_player.stream == null:
		_play_idle()
		return

	ignition_player.play()


## The idle loop is the engine's steady sound, but it waits while an acceleration
## lane is sounding and starts from the top when that lane releases.
func _play_idle() -> void:
	_sequence_active = false
	_idle_active = true

	if _idle_suppressed or idle_player.stream == null:
		return

	idle_player.play()


## The idle track must loop for as long as the engine runs. AudioStreamPlayer has
## no loop of its own, so the flag lives on the stream; it is also set in the
## mp3's import settings, and setting it here keeps the loop working even when a
## reimport leaves the Loop box unticked.
func _loop_idle_stream() -> void:
	var stream: AudioStream = idle_player.stream

	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
