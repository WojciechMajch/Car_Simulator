class_name VehicleDestructionFX
extends Node3D

const SOUND := preload("res://Sounds/vehicle/blast.wav")
const METAL := preload("res://Sounds/vehicle/metal_hit.wav")
const WARNING := preload("res://Sounds/vehicle/critical.wav")
const DEBRIS_GROUP: StringName = &"destruction_debris"
const DEBRIS_LIMIT: int = 30
const BURST_GROUP: StringName = &"active_vehicle_bursts"
static var _soft_texture: Texture2D
static var _mark_texture: GradientTexture2D

var density: float = 1.0
var _smoke: GPUParticles3D
var _flame: GPUParticles3D
var _embers: GPUParticles3D
var _warning: AudioStreamPlayer3D
var _clock: float


func _ready() -> void:
	set_process(false)


func set_stage(stage: int) -> void:
	if stage < 2:
		return
	if _smoke == null:
		_smoke = _particles(36, 3.8, 0.85, Color("#554d45ab"), 1.5, 0.25, false, false)
	if stage >= 3 and _flame == null:
		_flame = _particles(26, 0.85, 0.56, Color("#ff891dba"), 2.5, 1.2, false, true)
		_embers = _particles(14, 1.15, 0.10, Color("#ffbd4eff"), 4.0, -3.1, false, true)
		_warning = play_at(WARNING, global_position, -11.0, self)
	if stage >= 3:
		_flame.amount_ratio = 0.18 if stage == 3 else 1.0
		_embers.amount_ratio = 0.16 if stage == 3 else 1.0
		_smoke.amount_ratio = 0.85 if stage == 3 else 1.0
	set_process(stage == 3)
	if stage == 4 and is_instance_valid(_warning):
		_warning.stop()
		_warning.queue_free()


func _process(delta: float) -> void:
	_clock += delta
	_flame.amount_ratio = 0.10 + 0.32 * pow(maxf(0.0, sin(_clock * 2.8)), 3.0)
	_embers.amount_ratio = _flame.amount_ratio * 0.7
	if _clock >= 7.0:
		_clock = 0.0
		_warning = play_at(WARNING, global_position, -11.0, self)


func burn(fraction: float) -> void:
	_smoke.amount_ratio = fraction
	_flame.amount_ratio = fraction * fraction
	_embers.amount_ratio = fraction
	if fraction <= 0.0:
		for emitter: GPUParticles3D in [_smoke, _flame, _embers]:
			emitter.emitting = false


func burst(world: Node, point: Vector3, dust_point: Vector3, dusty: bool) -> void:
	var burst_fx := VehicleDestructionFX.new()
	var simultaneous: int = get_tree().get_nodes_in_group(BURST_GROUP).size()
	burst_fx.density = density / (1.0 + 0.35 * simultaneous)
	world.add_child(burst_fx)
	burst_fx.set_process(false)
	burst_fx.add_to_group(BURST_GROUP)
	burst_fx.global_position = point
	burst_fx._particles(22, 0.32, 1.5, Color("#fff5bbef"), 7.5, 1.0, true, true)
	burst_fx._particles(60, 1.25, 1.65, Color("#ff7820dc"), 10.5, 2.0, true, true)
	burst_fx._particles(68, 5.3, 2.25, Color("#3d3837c9"), 4.0, 0.55, true, false)
	burst_fx._particles(70, 1.8, 0.105, Color("#ffbe66ff"), 20.0, -8.0, true, true)
	if dusty:
		var dust := burst_fx._particles(66, 4.1, 2.6, Color("#af8565bd"), 8.0, -0.15, true, false)
		dust.global_position = dust_point + Vector3.UP * 0.1
		dust.restart()
	var light := OmniLight3D.new()
	light.light_color = Color("#ffc786")
	light.light_energy = 9.0
	light.omni_range = 23.0
	burst_fx.add_child(light)
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.48)
	fade.tween_callback(light.queue_free)
	play_at(SOUND, point, 0.0, burst_fx)
	burst_fx.get_tree().create_timer(7.0).timeout.connect(burst_fx.queue_free)


func _particles(
	count: int, lifetime: float, size: float, tint: Color, speed: float, gravity: float,
	burst_mode: bool, hot: bool
) -> GPUParticles3D:
	var gpu := GPUParticles3D.new()
	gpu.amount = maxi(1, roundi(count * density))
	gpu.lifetime = lifetime
	gpu.local_coords = false
	gpu.one_shot = burst_mode
	gpu.explosiveness = 0.95 if burst_mode else 0.0
	gpu.visibility_aabb = AABB(Vector3(-48, -32, -48), Vector3(96, 78, 96))
	var motion := ParticleProcessMaterial.new()
	motion.spread = 155.0 if burst_mode else 26.0
	motion.gravity = Vector3(0, gravity, 0)
	motion.direction = Vector3.UP
	motion.initial_velocity_min = speed * 0.35
	motion.initial_velocity_max = speed
	motion.damping_min = 0.5
	motion.damping_max = 2.0
	motion.scale_min = 0.58
	motion.scale_max = 1.35
	motion.color = tint
	var expansion := Curve.new()
	expansion.max_value = 2.0
	expansion.add_point(Vector2(0, 0.38))
	expansion.add_point(Vector2(0.35, 1.0))
	expansion.add_point(Vector2(1, 1.75 if size > 0.3 else 0.15))
	var scale_texture := CurveTexture.new()
	scale_texture.curve = expansion
	motion.scale_curve = scale_texture
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.15, 0.62, 1.0])
	colors.colors = PackedColorArray([
		Color(1, 1, 1, 0.55), Color.WHITE, Color(0.8, 0.65, 0.53, 0.56), Color(0.48, 0.38, 0.32, 0)
	])
	var ramp := GradientTexture1D.new()
	ramp.gradient = colors
	motion.color_ramp = ramp
	gpu.process_material = motion
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = size * 0.32
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _radial(false)
	if hot:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = material
	gpu.draw_pass_1 = quad
	add_child(gpu)
	return gpu


static func mark(target: Node3D, point: Vector3, normal: Vector3) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * randf_range(0.075, 0.11)
	var material := StandardMaterial3D.new()
	material.albedo_texture = _radial(true)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.89
	mesh.material = material
	var decal := MeshInstance3D.new()
	decal.mesh = mesh
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target.add_child(decal)
	var up: Vector3 = Vector3.RIGHT if absf(normal.y) > 0.98 else Vector3.UP
	decal.global_transform = Transform3D(Basis.looking_at(normal, up, true), point + normal * 0.007)
	return decal


static func _radial(impact: bool) -> Texture2D:
	var cached: Texture2D = _mark_texture if impact else _soft_texture
	if cached != null:
		return cached
	var gradient := Gradient.new()
	if impact:
		gradient.offsets = PackedFloat32Array([0, 0.23, 0.43, 0.58, 0.74, 1])
		gradient.colors = PackedColorArray([Color("#110d0cff"), Color("#17110dff"),
			Color("#665b4ded"), Color("#beb3a080"), Color("#2c201c52"), Color.TRANSPARENT])
	else:
		var noise := FastNoiseLite.new()
		noise.seed = 89
		noise.frequency = 0.095
		var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in 64:
			for x: int in 64:
				var radius: float = Vector2(x - 31.5, y - 31.5).length() / 31.0
				var turbulence: float = noise.get_noise_2d(x, y)
				var alpha: float = 1.0 - smoothstep(0.11, 0.95, radius + turbulence * 0.30)
				var shade: float = 0.82 + turbulence * 0.27
				image.set_pixel(x, y, Color(shade, shade, shade, alpha))
		image.generate_mipmaps()
		_soft_texture = ImageTexture.create_from_image(image)
		return _soft_texture
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_mark_texture = texture
	return texture


static func play_at(
	stream: AudioStream, point: Vector3, volume: float, parent: Node, delay: float = 0.0
) -> AudioStreamPlayer3D:
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.unit_size = 8.0
	audio.max_distance = 115.0
	audio.volume_db = volume
	audio.pitch_scale = randf_range(0.92, 1.07)
	parent.add_child(audio)
	audio.global_position = point
	audio.finished.connect(audio.queue_free)
	if delay <= 0.0:
		audio.play()
	else:
		audio.get_tree().create_timer(delay).timeout.connect(audio.play)
	return audio


static func shake(camera: Camera3D, intensity: float) -> void:
	if camera == null or intensity <= 0.0:
		return
	const KEY: StringName = &"blast_shake"
	var previous: Tween = camera.get_meta(KEY) if camera.has_meta(KEY) else null
	if previous != null:
		previous.kill()
	var tween := camera.create_tween()
	camera.set_meta(KEY, tween)
	for step: int in range(1, 9):
		var strength: float = intensity * pow(1.0 - float(step) / 8.0, 1.7)
		tween.tween_property(camera, "h_offset", randf_range(-strength, strength), 0.065)
		tween.parallel().tween_property(camera, "v_offset", randf_range(-strength, strength), 0.065)
	tween.tween_callback(camera.remove_meta.bind(KEY))
