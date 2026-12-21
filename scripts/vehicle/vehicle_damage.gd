class_name VehicleDamage
extends Node3D

enum Stage { MINOR = 1, MODERATE, CRITICAL, DESTROYED }

var settings: VehicleDamageSettings
var body: RigidBody3D
var health: float
var stage: Stage = Stage.MINOR
var _effects: VehicleDestructionFX
var _marks: Array[MeshInstance3D] = []
var _pending_blast: bool
var _burn_remaining: float


func _ready() -> void:
	health = settings.max_health


func power_fraction() -> float:
	var fraction: float = health / settings.max_health
	if stage == Stage.MINOR:
		return 1.0
	return lerpf(settings.minimum_power, 1.0, smoothstep(0.0, settings.smoke_threshold, fraction))


func take(amount: float, point := Vector3.INF) -> void:
	if amount <= 0.0 or stage == Stage.DESTROYED:
		return
	if point.is_finite():
		var mounts := body.get_node_or_null(^"Attachments")
		if mounts:
			amount = mounts.absorb(amount, point)
	health = maxf(0.0, health - amount)
	var fraction: float = health / settings.max_health
	var next: Stage = Stage.MINOR
	if health <= 0.0:
		next = Stage.DESTROYED
	elif fraction <= settings.critical_threshold:
		next = Stage.CRITICAL
	elif fraction <= settings.smoke_threshold:
		next = Stage.MODERATE
	if next == stage:
		return
	stage = next
	if _effects == null:
		_effects = VehicleDestructionFX.new()
		_effects.density = settings.particle_density
		add_child(_effects)
		_effects.position = Vector3(0, body.center_of_mass.y + 0.55, -0.85)
	_effects.set_stage(stage)
	if stage == Stage.DESTROYED:
		_pending_blast = true
		body.on_vehicle_destroyed()


func bullet(amount: float, point: Vector3, normal: Vector3) -> void:
	if settings.impact_mark_limit > 0 and not normal.is_zero_approx():
		while _marks.size() >= settings.impact_mark_limit:
			_marks.pop_front().queue_free()
		_marks.append(VehicleDestructionFX.mark(body, point, normal))
	VehicleDestructionFX.play_at(VehicleDestructionFX.METAL, point, -7.0, body)
	take(amount, point)


func _physics_process(delta: float) -> void:
	if _pending_blast:
		_pending_blast = false
		_detonate()
	elif _burn_remaining > 0.0:
		_burn_remaining = maxf(0.0, _burn_remaining - delta)
		_effects.burn(_burn_remaining / settings.burn_seconds)
		if _burn_remaining <= 0.0:
			get_tree().create_timer(4.0).timeout.connect(_effects.queue_free)


func _detonate() -> void:
	var world: Node = get_tree().current_scene
	if world == null:
		world = body.get_parent()
	var point: Vector3 = body.to_global(body.center_of_mass)
	var original_velocity: Vector3 = body.linear_velocity
	var original_spin: Vector3 = body.angular_velocity
	var forward: Vector3 = body.global_basis.z.normalized()
	body.sleeping = false
	body.apply_impulse(
		(Vector3.UP * 0.88 - forward * 0.25) * settings.wreck_impulse,
		body.global_basis * Vector3(0.42, body.center_of_mass.y, -0.72)
	)
	var shape := SphereShape3D.new()
	shape.radius = settings.blast_radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = point
	query.exclude = [body.get_rid()]
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	var struck: Dictionary = {}
	for overlap: Dictionary in space.intersect_shape(query, 96):
		var other := overlap.collider as RigidBody3D
		if other == null or struck.has(other):
			continue
		struck[other] = true
		var distance_vector: Vector3 = other.to_global(other.center_of_mass) - point
		var falloff: float = maxf(0.0, 1.0 - distance_vector.length() / settings.blast_radius)
		var direction: Vector3 = (distance_vector.normalized() + Vector3.UP * 0.32).normalized()
		other.apply_central_impulse(direction * settings.blast_impulse * falloff)
		if other.has_method("apply_damage"):
			other.apply_damage(settings.blast_damage * falloff, point)
	var ground_ray := PhysicsRayQueryParameters3D.create(
		point, point + Vector3.DOWN * 5.0, body.collision_mask | TireSurface.QUERY_LAYER, [body.get_rid()]
	)
	var ground: Dictionary = space.intersect_ray(ground_ray)
	var dusty: bool = not ground.is_empty() and (
		ground.collider.get_meta(TireSurface.SURFACE_KEY, TireSurface.Kind.ASPHALT) != TireSurface.Kind.ASPHALT
	)
	var dust_origin: Vector3 = ground.position if dusty else point
	_effects.burst(world, point, dust_origin, dusty)
	var camera: Camera3D = body.get_viewport().get_camera_3d()
	if camera != null and settings.shake_radius > 0.0:
		var proximity: float = 1.0 - camera.global_position.distance_to(point) / settings.shake_radius
		VehicleDestructionFX.shake(camera, settings.shake_strength * maxf(0.0, proximity))
	_burn_remaining = settings.burn_seconds
	_char_model()
	_launch_debris(world, point, original_velocity, original_spin)


func _char_model() -> void:
	var model: Node3D = body.get_node_or_null(^"car_model") as Node3D
	if model == null:
		return
	var soot := ShaderMaterial.new()
	soot.shader = preload("res://scripts/vehicle/wreck_soot.gdshader")
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var glass: bool = false
		for surface: int in mesh.mesh.get_surface_count():
			var material: Material = mesh.get_active_material(surface)
			if material != null and ("glass" in material.resource_name.to_lower()
					or "window" in material.resource_name.to_lower()):
				glass = true
				break
		if glass and mesh.mesh.get_surface_count() == 1:
			mesh.hide()
		else:
			mesh.material_override = soot


func _launch_debris(world: Node, point: Vector3, velocity: Vector3, spin: Vector3) -> void:
	var available: int = VehicleDestructionFX.DEBRIS_LIMIT - get_tree().get_nodes_in_group(
		VehicleDestructionFX.DEBRIS_GROUP
	).size()
	for index: int in mini(settings.detached_wheels, available):
		var data: Dictionary = body.take_wreck_wheel(index)
		if data.is_empty():
			continue
		var radius: float = data.radius
		var collider := CylinderShape3D.new()
		collider.radius = radius
		collider.height = radius * 0.70
		var debris: RigidBody3D = _debris(world, data.center, collider, 18.0)
		var wheel: Node3D = data.node
		wheel.reparent(debris, true)
		var collision := debris.get_child(0) as CollisionShape3D
		collision.global_basis = Basis(Quaternion(Vector3.UP, body.global_basis.x.normalized()))
		_launch(debris, point, velocity, spin, 4.5)
		available -= 1
	if available > 0 and settings.detach_bumper and _launch_bumper(world, point, velocity, spin):
		available -= 1
	for index: int in mini(settings.fragments, available):
		var size := Vector3(randf_range(0.17, 0.42), 0.065, randf_range(0.18, 0.51))
		var collider := BoxShape3D.new()
		collider.size = size
		var scatter: Vector3 = Vector3(randf_range(-1, 1), 0.48, randf_range(-1.5, 1.5))
		var debris: RigidBody3D = _debris(world, point + scatter, collider, 1.8)
		var panel := MeshInstance3D.new()
		var contour := PrismMesh.new()
		contour.size = size
		panel.mesh = contour
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#35302c")
		material.metallic = 0.72
		panel.material_override = material
		debris.add_child(panel)
		_launch(debris, point, velocity, spin, randf_range(4.0, 10.0))


func _launch_bumper(world: Node, point: Vector3, velocity: Vector3, spin: Vector3) -> bool:
	var model := body.get_node_or_null(^"car_model") as Node3D
	if model == null:
		return false
	for node: Node in model.find_children("bumper*", "MeshInstance3D", true, false):
		var bumper := node as MeshInstance3D
		if bumper.mesh == null:
			continue
		var bounds: AABB = bumper.get_aabb()
		var shape := BoxShape3D.new()
		shape.size = (bounds.size * bumper.global_basis.get_scale().abs()).max(Vector3.ONE * 0.06)
		var center: Vector3 = bumper.to_global(bounds.get_center())
		var debris: RigidBody3D = _debris(world, center, shape, 8.0)
		debris.global_basis = bumper.global_basis.orthonormalized()
		bumper.reparent(debris, true)
		_launch(debris, point, velocity, spin, 5.0)
		return true
	return false


func _debris(world: Node, point: Vector3, shape: Shape3D, mass_kg: float) -> RigidBody3D:
	var debris := RigidBody3D.new()
	debris.mass = mass_kg
	debris.continuous_cd = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	debris.add_child(collision)
	world.add_child(debris)
	debris.global_position = point
	debris.add_to_group(VehicleDestructionFX.DEBRIS_GROUP)
	debris.add_collision_exception_with(body)
	get_tree().create_timer(settings.debris_lifetime).timeout.connect(debris.queue_free)
	return debris


func _launch(debris: RigidBody3D, point: Vector3, velocity: Vector3, spin: Vector3, strength: float) -> void:
	var offset: Vector3 = debris.global_position - point
	debris.linear_velocity = velocity + spin.cross(offset)
	debris.angular_velocity = spin
	var outward: Vector3 = (offset + Vector3.UP * 0.85).normalized()
	debris.apply_impulse(
		outward * strength * debris.mass,
		Vector3(randf_range(-0.15, 0.15), 0.02, randf_range(-0.15, 0.15))
	)
