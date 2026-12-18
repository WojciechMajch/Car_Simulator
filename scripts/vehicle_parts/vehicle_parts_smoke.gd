class_name VehiclePartsSmoke
extends VehicleDestructionFX
## Steam from an overheating engine. Shows only VehiclePartsState.steam (0..1),
## so whoever owns that value decides the steam for everyone. It leaves the gap
## under the hood, or rises straight from the bay when the hood is open. Reuses
## the destruction smoke particles with a budget and a visibility range.

const NODE_NAME: StringName = &"EngineSmoke"
## Below this no steam is emitted.
const MIN_LEVEL: float = 0.01

var state: VehiclePartsState
var rig: VehiclePartsRig
var emitter: GPUParticles3D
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
	# Steam seeps out along the hood gap, about the engine's width.
	var gap := Vector3(maxf(engine.size.x if engine.size != Vector3.ZERO else body.size.x * 0.5, 0.4) * 0.4, 0.02, 0.06)
	emitter = _emitter(s.steam_particles, 2.4, 0.75, s.steam_color, 0.9, 0.2, Vector3.UP, gap)
	hiss = AudioStreamPlayer3D.new()
	hiss.name = "Hiss"
	hiss.stream = VehiclePartsSounds.get_sound(VehiclePartsSounds.HISS)
	hiss.max_distance = 25.0
	hiss.position = _bay_closed
	add_child(hiss)
	set_process(true)


func _process(_delta: float) -> void:
	emitter.position = _bay_open if rig != null and rig.is_open() else _bay_closed
	var steam: float = state.steam
	emitter.amount_ratio = clampf(steam, 0.0, 1.0)
	emitter.emitting = steam > MIN_LEVEL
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
	# Keep the steam white instead of the fire smoke's warm fade.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	return gpu
