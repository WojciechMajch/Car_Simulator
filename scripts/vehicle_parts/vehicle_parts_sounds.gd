class_name VehiclePartsSounds
extends RefCounted
## Engine sounds made in code (no audio files): the solenoid click of a
## starter without power, a starter cranking an engine that won't fire, and the
## looping hiss of a boiling radiator.

const MIX_RATE: int = 22050
const HISS: StringName = &"hiss"

static var _click: AudioStreamWAV
static var _crank: AudioStreamWAV
static var _hiss: AudioStreamWAV


static func get_sound(kind: StringName) -> AudioStreamWAV:
	match kind:
		VehiclePartsState.SOUND_CLICK:
			if _click == null:
				_click = _make_click()
			return _click
		VehiclePartsState.SOUND_CRANK:
			if _crank == null:
				_crank = _make_crank()
			return _crank
		HISS:
			if _hiss == null:
				_hiss = _make_hiss()
			return _hiss
	return null


## Two dry clicks: the solenoid pulling in and dropping out.
static func _make_click() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var samples := PackedFloat32Array()
	samples.resize(int(MIX_RATE * 0.32))
	for index in samples.size():
		var t: float = float(index) / MIX_RATE
		var value: float = 0.0
		for hit: float in [0.0, 0.17]:
			var local: float = t - hit
			if local >= 0.0 and local < 0.06:
				var decay: float = exp(-local * 140.0)
				value += (rng.randf_range(-1.0, 1.0) * 0.55 + sin(TAU * 1900.0 * local) * 0.35
					+ sin(TAU * 180.0 * local) * 0.6) * decay
		samples[index] = value
	return _to_wav(samples, 0.8)


## About 1.2 s of starter whine with the engine's compression pulses.
static func _make_crank() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var samples := PackedFloat32Array()
	samples.resize(int(MIX_RATE * 1.2))
	var phase: float = 0.0
	for index in samples.size():
		var t: float = float(index) / MIX_RATE
		var pulse_rate: float = 7.5 + 1.5 * minf(t / 0.4, 1.0)
		var pulse: float = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(TAU * pulse_rate * t), 2.0)
		phase += TAU * (95.0 + 25.0 * pulse) / MIX_RATE
		var motor: float = sin(phase) * 0.5 + sin(phase * 2.0) * 0.25 + sin(phase * 7.3) * 0.08
		var grit: float = rng.randf_range(-1.0, 1.0) * 0.18
		var envelope: float = minf(t / 0.03, 1.0) * minf((1.2 - t) / 0.12, 1.0)
		samples[index] = (motor + grit) * pulse * envelope
	return _to_wav(samples, 0.7)


## A 2 s loop of steam hiss with slow bubbling.
static func _make_hiss() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var samples := PackedFloat32Array()
	samples.resize(MIX_RATE * 2)
	var previous: float = 0.0
	for index in samples.size():
		var t: float = float(index) / MIX_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		var bright: float = noise - previous
		previous = noise
		# Whole cycles in 2 s, so the loop has no seam.
		var bubble: float = 0.7 + 0.3 * sin(TAU * 3.0 * t) * sin(TAU * 5.5 * t)
		samples[index] = bright * bubble
	var wav := _to_wav(samples, 0.5)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples.size()
	return wav


static func _to_wav(samples: PackedFloat32Array, gain: float) -> AudioStreamWAV:
	var peak: float = 0.0001
	for value: float in samples:
		peak = maxf(peak, absf(value))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for index in samples.size():
		data.encode_s16(index * 2, int(clampf(samples[index] / peak * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
