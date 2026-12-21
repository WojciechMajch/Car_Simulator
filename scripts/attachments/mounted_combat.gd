class_name MountedCombat
extends Node3D
## World-space projectiles and burns keep ticking independently of the current driver.
const Mount = VehicleAttachments.Mount
var selected := Mount.BURNER
var shots: Array[Dictionary] = []
var burning: Dictionary = {}
var jet := VehicleDestructionFX.new()
var heat := OmniLight3D.new()
var status := Label.new()
var sight := Label.new()
var last_rig: VehicleAttachments
var cooldown := 0.0


func _ready() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	for label in [status, sight]:
		hud.add_child(label)
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_color", Color("f6c888"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.hide()
	status.position = Vector2(22, 30)
	sight.text = "⊕"
	sight.add_theme_font_size_override("font_size", 24)
	add_child(jet)
	jet.hide()
	for color in [Color("ff6809ea"), Color("ffdb65ef"), Color("39332ba0")]:
		var smoke: bool = color.r < 0.5
		var particles := jet._particles(48, 0.42, 0.84 if color.g > 0.7 else 1.6,
			color, 35, 1.8 if smoke else 0.6, false, not smoke)
		particles.local_coords = true
		particles.emitting = false
		var motion := particles.process_material as ParticleProcessMaterial
		motion.direction = Vector3.FORWARD
		motion.spread = 5 if smoke else 3.8
	jet.add_child(heat)
	heat.light_color = Color("ff812a")
	heat.omni_range = 6


func drive(rig: VehicleAttachments, camera: Camera3D, enabled: bool, delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	status.hide()
	sight.hide()
	var firing := false
	var readout := PackedStringArray()
	if enabled and rig and not rig.car.is_destroyed() and rig.has_weapons():
		if not rig.fitted(selected):
			var other := Mount.RACK if selected == Mount.BURNER else Mount.BURNER
			if rig.fitted(other):
				selected = other
		var pixel := camera.get_viewport().get_visible_rect().size * Vector2(0.5, 0.35)
		sight.position = pixel - sight.get_minimum_size() * 0.5
		sight.show()
		var origin := camera.project_ray_origin(pixel)
		var end := origin + camera.project_ray_normal(pixel) * 180
		var aim := _trace(origin, end, rig.car)
		var target: Vector3 = aim.get("position", end)
		if selected == Mount.BURNER:
			var nozzle := rig.models[Mount.BURNER]
			var direction := nozzle.global_position.direction_to(target)
			if not direction.is_zero_approx():
				nozzle.look_at(target, Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP)
				if Input.is_action_pressed("weapon_fire"):
					firing = flame(rig, direction, delta)
		elif Input.is_action_just_pressed("weapon_fire"):
			launch(rig, target)
		if rig.fitted(Mount.BURNER):
			readout.append("%sFlame  %.1f L" % ["▶ " if selected == Mount.BURNER else "", rig.fuel])
		if rig.fitted(Mount.RACK):
			readout.append("%sSpears  %d / 5" % ["▶ " if selected == Mount.RACK else "", rig.spears.size()])
		if readout.size() == 2:
			readout.append("[Wheel] Switch")
	if enabled and rig and not rig.car.is_destroyed() and not rig.armor.is_empty():
		var protection := 0.0
		for remaining: float in rig.armor.values():
			protection += remaining
		readout.append("Armor  +%d HP" % ceili(protection))
	if not readout.is_empty():
		status.text = "    ".join(readout)
		status.show()
	if not firing and jet.visible:
		jet.hide()
		for node in jet.get_children():
			if node is GPUParticles3D:
				node.emitting = false
		if is_instance_valid(last_rig):
			last_rig.changed.emit()
	last_rig = rig


func _trace(start: Vector3, end: Vector3, source: RigidBody3D) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, end, 1)
	if is_instance_valid(source):
		query.exclude = [source.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func flame(rig: VehicleAttachments, direction: Vector3, delta: float) -> bool:
	if not rig.fitted(Mount.BURNER) or rig.fuel <= 0 or rig.car.is_destroyed():
		return false
	var rules := rig.rules
	rig.fuel = maxf(0.0, rig.fuel - rules.liters_per_second * delta)
	var base := rig.models[Mount.BURNER].global_position
	var tip := base + direction * 1.08
	var length := rules.flame_range
	for angle in [0.0, -0.044, 0.044]:
		var ray := direction.rotated(Vector3.UP, angle)
		var hit := _trace(base, tip + ray * rules.flame_range, rig.car)
		if hit.is_empty():
			continue
		if angle == 0.0:
			length = tip.distance_to(hit.position)
		var body := hit.collider as Node3D
		if body and body.has_method("apply_damage"):
			ignite(body, rules, hit.position)
	jet.show()
	jet.global_position = tip
	jet.look_at(tip + direction, Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP)
	heat.position.z = -minf(2.0, length)
	heat.light_energy = randf_range(2.8, 5.2)
	for node in jet.get_children():
		if node is GPUParticles3D:
			var material := node.process_material as ParticleProcessMaterial
			material.initial_velocity_max = maxf(0.01, length / node.lifetime)
			material.initial_velocity_min = material.initial_velocity_max * 0.75
			node.emitting = true
	return true


func ignite(body: Node3D, rules: AttachmentRules, hit: Vector3) -> void:
	if not burning.has(body):
		var fx := VehicleDestructionFX.new()
		body.add_child(fx)
		fx.position = body.center_of_mass + Vector3.UP * 0.55 if body is RigidBody3D else Vector3.UP * 0.65
		fx._particles(38, 0.94, 0.78, Color("ff851cde"), 2.6, 1.4, false, true)
		fx._particles(25, 2.4, 1.2, Color("403832a9"), 2.2, 0.6, false, false)
		burning[body] = {"fx": fx}
	burning[body].remaining = rules.burn_duration
	burning[body].rate = rules.fire_damage_per_second
	burning[body].point = body.to_local(hit)


func launch(rig: VehicleAttachments, target: Vector3) -> bool:
	if cooldown > 0 or not rig.fitted(Mount.RACK) or rig.spears.is_empty() or rig.car.is_destroyed():
		return false
	var spear: MeshInstance3D = rig.spears.pop_back()
	spear.reparent(self, true)
	var direction := spear.global_position.direction_to(target)
	spear.look_at(target, Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP)
	var velocity := direction * rig.rules.launch_speed + rig.car.linear_velocity
	if rig.plans.has(Mount.RELOAD):
		rig.models[Mount.RELOAD].position = rig._spear_position(rig.spears.size())
	shots.append({"node": spear, "velocity": velocity, "life": 12.0, "source": rig.car, "rules": rig.rules})
	cooldown = 0.4
	rig.changed.emit()
	return true


func _physics_process(delta: float) -> void:
	for body in burning.keys():
		var burn: Dictionary = burning[body]
		if not is_instance_valid(body):
			burning.erase(body)
			continue
		var amount: float = minf(delta, burn.remaining) * burn.rate
		if body is RigidBody3D:
			body.apply_damage(amount, body.to_global(burn.point))
		elif body is PlayerController and body.active:
			body.apply_damage(amount)
		burn.remaining -= delta
		if burn.remaining <= 0 or (body is RigidBody3D and body.is_destroyed()) or (body is PlayerController and (not body.active or body.health == body.max_health)):
			burn.fx.queue_free()
			burning.erase(body)
	for i in range(shots.size() - 1, -1, -1):
		var shot := shots[i]
		var spear: MeshInstance3D = shot.node
		shot.velocity.y -= 9.81 * delta
		shot.life -= delta
		var step: Vector3 = shot.velocity * delta
		var tip := spear.global_position - spear.global_basis.z
		var source: RigidBody3D = shot.source if is_instance_valid(shot.source) else null
		var hit := _trace(tip, tip + step, source)
		if not hit.is_empty() or shot.life <= 0:
			if not hit.is_empty():
				explode(hit.position, shot.rules)
			spear.queue_free()
			shots.remove_at(i)
		else:
			spear.global_position += step
			spear.look_at(spear.global_position + step)


func explode(point: Vector3, rules: AttachmentRules) -> void:
	var shape := SphereShape3D.new()
	shape.radius = rules.blast_radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	query.shape = shape
	query.transform.origin = point
	var struck := {}
	for overlap in get_world_3d().direct_space_state.intersect_shape(query, 96):
		var body := overlap.collider as Node3D
		if not body or struck.has(body):
			continue
		struck[body] = true
		var center := body.global_position
		if body is RigidBody3D:
			center = body.to_global(body.center_of_mass)
		var offset := center - point
		var falloff := clampf(1.0 - offset.length() / rules.blast_radius, 0, 1)
		var push := (offset.normalized() + Vector3.UP * 0.45).normalized() * falloff
		if body is RigidBody3D:
			body.apply_impulse(push * rules.blast_impulse, center - body.global_position - offset.limit_length(1.4))
			if body.has_method("apply_damage"):
				body.apply_damage(rules.blast_damage * falloff, point)
		elif body is PlayerController:
			body.apply_damage(rules.blast_damage * falloff)
			body.velocity += push * 10
	jet.burst(self, point, point, true)
	var camera := get_viewport().get_camera_3d()
	if camera:
		VehicleDestructionFX.shake(camera, 0.18 * maxf(0, 1 - camera.global_position.distance_to(point) / 32))
