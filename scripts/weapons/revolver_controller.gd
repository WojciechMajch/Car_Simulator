class_name RevolverController
extends EquippedItem

const SHOT = preload("res://Sounds/revolver/shot.wav")
const DRY = preload("res://Sounds/revolver/dry.wav")
const OPEN = preload("res://Sounds/revolver/open.wav")
const LOAD = preload("res://Sounds/revolver/load.wav")
const CLOSE = preload("res://Sounds/revolver/close.wav")
const INSERT_TIME: float = 0.62

var definition: RevolverDefinition
var state: Dictionary
var view: RevolverView
var aim: float = 0.0
var reload_phase: float = -1.0
var shot_cooldown: float = 0.0
var _kick: float = 0.0
var _flash_time: float = 0.0
var _equip: float = 0.0
var _sound: AudioStreamPlayer
var _camera: PlayerCamera
var _smoke: CPUParticles3D


func configure(
	item: RevolverDefinition, slot_state: Dictionary, model: RevolverView,
	camera: PlayerCamera, audio: AudioStreamPlayer
) -> void:
	definition = item
	state = slot_state
	view = model
	_camera = camera
	_sound = audio
	_smoke = _puffs(12, Color(0.58, 0.57, 0.52, 0.34), 0.008, 0.29)
	view.add_child(_smoke)
	_smoke.position = RevolverView.MUZZLE
	_smoke.direction = Vector3.FORWARD
	_smoke.gravity = Vector3(0, 0.7, 0)
	view.position = Vector3(0.225, -0.37, -0.41)


func primary_action() -> void:
	fire()


func secondary_action() -> void:
	reload()


func aim_weight() -> float:
	return aim


func status_text() -> String:
	return "%d / %d" % [rounds(), definition.capacity]


func rounds() -> int:
	return int(state["rounds"])


func reload() -> void:
	if reload_phase >= 0.0 or rounds() >= definition.capacity:
		return
	reload_phase = 0.0


func tick(delta: float) -> void:
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	if reload_phase < 0.0:
		return

	var old: float = reload_phase
	reload_phase += delta / definition.reload_duration
	if old < 0.16 and reload_phase >= 0.16:
		_play(OPEN)
	if old < INSERT_TIME and reload_phase >= INSERT_TIME:
		state["rounds"] = definition.capacity
		_play(LOAD)
	if old < 0.81 and reload_phase >= 0.81:
		_play(CLOSE)
	if reload_phase >= 1.0:
		reload_phase = -1.0


func fire() -> bool:
	if reload_phase >= 0.0 or shot_cooldown > 0.0 or _equip < 0.62:
		return false

	shot_cooldown = maxf(definition.firing_delay, 0.05)
	if rounds() <= 0:
		_kick = 0.19
		_play(DRY)
		return false

	state["rounds"] = rounds() - 1
	state["chamber"] = posmod(int(state["chamber"]) + 1, 6)
	_kick = 1.0
	_flash_time = 0.045
	_camera.recoil += 0.032 * lerpf(1.0, 0.72, aim)
	_smoke.restart()
	_smoke.emitting = true
	_play(SHOT)
	_play_report()
	_shoot_ray()
	return true


func animate(delta: float, aiming: bool) -> void:
	_equip = move_toward(_equip, 1.0, delta * 3.8)
	var wants_aim: bool = aiming and reload_phase < 0.0
	aim = lerpf(aim, 1.0 if wants_aim else 0.0, 1.0 - exp(-13.0 * delta))
	_kick *= exp(-11.0 * delta)
	_flash_time = maxf(0.0, _flash_time - delta)
	var phase: float = float(Time.get_ticks_msec()) * 0.001
	var sway: float = 1.0 - aim
	var hip := Vector3(0.20, -0.151, -0.43)
	var sight := Vector3(0.0, -RevolverView.SIGHT_LINE, -0.255)
	var reload_pose: float = sin(reload_phase * PI) if reload_phase >= 0.0 else 0.0
	view.position = hip.lerp(sight, aim)
	view.position += Vector3(
		(_camera.motion_bob.x * 0.014 + _camera.look_sway.x * 0.32) * sway,
		(sin(phase * 2.4) * 0.003 + _camera.motion_bob.y * 0.012 - _camera.landing_motion * 0.45
			+ clampf((_camera.target as PlayerController).velocity.y * 0.003, -0.020, 0.020)) * sway
			- (1.0 - smoothstep(0.0, 1.0, _equip)) * 0.31 - reload_pose * 0.039,
		_kick * 0.043 + reload_pose * 0.010
	)
	view.rotation = Vector3(_kick * 0.17 - reload_pose * 0.27, reload_pose * 0.35,
		-0.041 * sway + reload_pose * -0.34)
	view.update_parts(_kick, reload_phase, int(state["chamber"]), definition.capacity - rounds(), _flash_time > 0.0)


func _play(stream: AudioStream) -> void:
	_sound.stream = stream
	_sound.pitch_scale = randf_range(0.95, 1.05)
	_sound.play()


func _play_report() -> void:
	var world: Node = _camera.get_tree().current_scene
	if world == null:
		return
	var echo := VehicleDestructionFX.play_at(SHOT, _camera.global_position + _camera.global_basis.z * 11.0,
		-21.0, world, 0.12)
	echo.pitch_scale = 0.72


func _shoot_ray() -> void:
	var basis: Basis = _camera.global_basis
	var spread: float = deg_to_rad(lerpf(definition.hip_spread_degrees, definition.aimed_spread_degrees, aim))
	var forward: Vector3 = (-basis.z + basis.x * randf_range(-spread, spread)
		+ basis.y * randf_range(-spread, spread)).normalized()
	var from: Vector3 = _camera.global_position
	var player := _camera.target as CollisionObject3D
	var ray := PhysicsRayQueryParameters3D.create(
		from, from + forward * definition.range_m, definition.hit_mask, [player.get_rid()]
	)
	var hit: Dictionary = _camera.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return

	var collider: Object = hit.collider
	var point: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	if collider.has_method("apply_bullet_damage"):
		collider.apply_bullet_damage(definition.damage, point, normal)
	else:
		if collider.has_method("apply_damage"):
			collider.apply_damage(definition.damage)
		var target := collider as Node3D
		if is_instance_valid(target) and not normal.is_zero_approx():
			const GROUP: StringName = &"shot_marks"
			var marks: Array[Node] = target.get_tree().get_nodes_in_group(GROUP)
			if marks.size() >= 48:
				marks.front().queue_free()
			var mark := VehicleDestructionFX.mark(target, point, normal)
			mark.add_to_group(GROUP)
			target.get_tree().create_timer(30.0).timeout.connect(mark.queue_free)
	var impact_color := Color(0.78, 0.72, 0.61)
	if collider.get_meta(TireSurface.SURFACE_KEY, TireSurface.Kind.ASPHALT) == TireSurface.Kind.DIRT:
		impact_color = Color(0.67, 0.45, 0.29)
	elif collider is RigidBody3D:
		impact_color = Color(1.0, 0.69, 0.30)
	var impact := _puffs(11, impact_color, 0.016, 0.39)
	var world: Node = _camera.get_tree().current_scene
	if world == null:
		world = _camera.get_tree().root
	world.add_child(impact)
	impact.global_position = point + normal * 0.018
	impact.direction = normal
	impact.initial_velocity_min = 1.1
	impact.initial_velocity_max = 3.5
	impact.finished.connect(impact.queue_free)
	impact.emitting = true


func _puffs(amount: int, color: Color, radius: float, lifetime: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = lifetime
	particles.explosiveness = 1.0
	particles.spread = 46.0
	particles.initial_velocity_min = 0.3
	particles.initial_velocity_max = 1.15
	particles.scale_amount_min = 0.48
	particles.scale_amount_max = 1.55
	var fade := Gradient.new()
	fade.colors = PackedColorArray([color, Color(color, 0.0)])
	particles.color_ramp = fade
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 3
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = material
	particles.mesh = sphere
	return particles
