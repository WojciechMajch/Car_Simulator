class_name VehiclePartsSmoke
extends VehicleDestructionFX
## Smoke from a damaged engine. Shows only what VehiclePartsState.smoke says
## (0..1 per kind), so whoever owns that value decides the smoke for everyone.
## Steam and oil smoke leave the engine bay (gap under the hood, or straight up
## when it is open); soot leaves the exhaust. Reuses the destruction smoke
## particles with a per-kind budget and a visibility range.

const NODE_NAME: StringName = &"EngineSmoke"
## Below this a kind stops emitting.
const MIN_LEVEL: float = 0.01

var state: VehiclePartsState
var rig: VehiclePartsRig
var emitters: Dictionary = {}
var hiss: AudioStreamPlayer3D
var _bay_closed: Vector3
var _bay_open: Vector3


static func of(vehicle: Node) -> VehiclePartsSmoke:
	return vehicle.get_node_or_null(NodePath(String(NODE_NAME))) as VehiclePartsSmoke if vehicle != null else null


## `engine` is the engine block's box in vehicle space (empty without an engine
## model); `body` the car's. The front is -Z.
func build(parts_state: VehiclePartsState, parts_rig: VehiclePartsRig, engine: AABB, body: AABB) -> void:
	state = parts_state
	rig = parts_rig
	var s: VehiclePartsSmokeSettings = state.smoke_settings
	if engine.size == Vector3.ZERO:
		_bay_closed = Vector3(body.get_center().x, body.position.y + body.size.y * 0.55, body.position.z + 0.15)
		_bay_open = _bay_closed
	else:
		_bay_closed = Vector3(engine.get_center().x, engine.end.y, engine.position.z)
		_bay_open = Vector3(engine.get_center().x, engine.end.y, engine.get_center().z)
	var exhaust := Vector3(body.get_center().x + body.size.x * 0.2, body.position.y + 0.3, body.end.z)
	# Steam and oil seep out along the hood gap, about the engine's width.
	var gap := Vector3(maxf(engine.size.x if engine.size != Vector3.ZERO else body.size.x * 0.5, 0.4) * 0.4, 0.02, 0.06)
	emitters[VehiclePartsState.SMOKE_STEAM] = _emitter(s.steam_particles, 2.4, 0.75, s.steam_color, 0.9, 0.2, Vector3.UP, gap)
	emitters[VehiclePartsState.SMOKE_OIL] = _emitter(s.oil_particles, 3.2, 0.9, s.oil_color, 0.7, 0.12, Vector3.UP, gap)
	emitters[VehiclePartsState.SMOKE_SOOT] = _emitter(s.soot_particles, 1.6, 0.5, s.soot_color, 2.6, 0.25, Vector3(0, 0.35, 1).normalized(), Vector3.ONE * 0.04)
	(emitters[VehiclePartsState.SMOKE_SOOT] as GPUParticles3D).position = exhaust
	hiss = AudioStreamPlayer3D.new()
	hiss.name = "Hiss"
	hiss.stream = VehiclePartsSounds.get_sound(VehiclePartsSounds.HISS)
	hiss.max_distance = 25.0
	hiss.position = _bay_closed
	add_child(hiss)
	set_process(true)


func _process(_delta: float) -> void:
	var bay: Vector3 = _bay_open if rig != null and rig.is_open() else _bay_closed
	for kind: StringName in emitters:
		var emitter: GPUParticles3D = emitters[kind]
		var level: float = state.smoke[kind]
		emitter.amount_ratio = clampf(level, 0.0, 1.0)
		emitter.emitting = level > MIN_LEVEL
		if kind != VehiclePartsState.SMOKE_SOOT:
			emitter.position = bay
	var steam: float = state.smoke[VehiclePartsState.SMOKE_STEAM]
	var hissing: bool = steam >= state.smoke_settings.hiss_level
	if hissing != hiss.playing:
		hiss.playing = hissing
	hiss.volume_db = linear_to_db(clampf(steam, 0.05, 1.0)) - 8.0


func _emitter(count: int, lifetime: float, size: float, tint: Color, speed: float, lift: float, direction: Vector3,
		extents: Vector3) -> GPUParticles3D:
	var gpu: GPUParticles3D = _particles(count, lifetime, size, tint, speed, lift, false, false)
	gpu.emitting = false
	gpu.visibility_range_end = state.smoke_settings.visibility_range
	gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := gpu.process_material as ParticleProcessMaterial
	motion.direction = direction
	motion.spread = 30.0
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = extents
	# Keep each kind's own colour instead of the fire smoke's warm fade.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	return gpu
