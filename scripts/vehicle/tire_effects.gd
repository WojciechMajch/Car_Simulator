class_name TireEffects
extends Node3D
## Tire smoke and chassis dust use separate bounded particle pools so impacts
## cannot evict tire trails. Both particles and marks are placed in world space.

const MOTION_SHADER: Shader = preload("res://scripts/vehicle/tire_particle_motion.gdshader")
const DRAW_SHADER: Shader = preload("res://scripts/vehicle/tire_particle_draw.gdshader")
const EMIT_FLAGS: int = (
	GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
	| GPUParticles3D.EMIT_FLAG_COLOR | GPUParticles3D.EMIT_FLAG_CUSTOM
)

class Trail:
	var particle_credit: float = 0.0
	var last_point: Vector3
	var last_normal: Vector3
	var last_color: Color
	var has_point: bool = false


class Mark:
	var a: Vector3
	var b: Vector3
	var c: Vector3
	var d: Vector3
	var start_color: Color
	var end_color: Color
	var born: float


var settings: TireEffectSettings
var _trails: Array[Trail] = [Trail.new(), Trail.new(), Trail.new(), Trail.new()]
var _marks: Array[Mark] = []
var _first_mark: int = 0
var _mark_count: int = 0
var _time: float = 0.0
var _mark_update: float = 0.0
var _mark_mesh := ImmediateMesh.new()
var _mark_material := StandardMaterial3D.new()
var _particles: GPUParticles3D
var _impact_particles: GPUParticles3D
var _surface_ray: PhysicsRayQueryParameters3D
var _had_marks: bool = false
var _impact_credit: float = 0.0


func _ready() -> void:
	if settings == null:
		settings = TireEffectSettings.new()
	_surface_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, TireSurface.QUERY_LAYER)
	_surface_ray.hit_back_faces = true
	_marks.resize(settings.mark_segment_budget)
	for i in _marks.size():
		_marks[i] = Mark.new()

	_mark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mark_material.vertex_color_use_as_albedo = true
	var marks := MeshInstance3D.new()
	marks.top_level = true
	marks.mesh = _mark_mesh
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marks)
	marks.global_transform = Transform3D.IDENTITY

	if settings.particles_enabled and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_particles = _create_particle_pool(settings.particle_budget, settings.particle_lifetime)
		if settings.impact_dust_enabled:
			_impact_particles = _create_particle_pool(settings.impact_particle_budget, settings.impact_particle_lifetime)
			_impact_credit = float(settings.impact_particle_budget) * 0.68


func _create_particle_pool(budget: int, lifetime: float) -> GPUParticles3D:
	var motion := ShaderMaterial.new()
	motion.shader = MOTION_SHADER
	var draw := ShaderMaterial.new()
	draw.shader = DRAW_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = draw

	var pool := GPUParticles3D.new()
	pool.emitting = false
	pool.local_coords = false
	pool.amount = budget
	pool.lifetime = lifetime
	pool.fixed_fps = 60
	pool.visibility_aabb = AABB(Vector3(-220, -24, -220), Vector3(440, 60, 440))
	pool.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.process_material = motion
	pool.draw_pass_1 = quad
	add_child(pool)

	return pool


func _physics_process(delta: float) -> void:
	_time += delta
	if _impact_particles != null:
		var capacity: float = float(_impact_particles.amount)
		_impact_credit = minf(
			capacity * 0.68, _impact_credit + capacity / _impact_particles.lifetime * delta
		)
	_mark_update += delta
	if _mark_update < 0.075 or (_mark_count == 0 and not _had_marks):
		return

	_mark_update = fmod(_mark_update, 0.075)
	_redraw_marks()


func leave_ground(wheel: int) -> void:
	var trail: Trail = _trails[wheel]
	trail.has_point = false
	trail.particle_credit = 0.0


func break_trails() -> void:
	for wheel in _trails.size():
		leave_ground(wheel)


func update_wheel(
	wheel: int, point: Vector3, normal: Vector3, velocity: Vector3, slip_angle: float,
	lateral_speed: float, road_speed: float, wheel_speed: float, load: float,
	collider: CollisionObject3D, delta: float, longitudinal_load: float = 0.0
) -> void:
	if not settings.particles_enabled and not settings.marks_enabled:
		return

	var trail: Trail = _trails[wheel]
	var scrub: float = absf(lateral_speed) * smoothstep(0.09, 0.48, absf(slip_angle))
	var longitudinal_slip: float = absf(wheel_speed - road_speed)
	var contact_factor: float = smoothstep(0.4, 3.0, maxf(velocity.length(), absf(wheel_speed)))
	var slip_speed: float = Vector2(scrub, longitudinal_slip * 1.45).length() * contact_factor
	# Loose material is thrown clear under heavy driving or braking shear,
	# even before the tire breaks away. This contribution does not lay rubber.
	var effort: float = smoothstep(0.58, 1.10, longitudinal_load) * contact_factor
	var min_slip: float = settings.smoke_threshold * 0.5
	if (slip_speed <= min_slip and effort <= 0.0) or load <= 0.025:
		leave_ground(wheel)
		return

	var sample: Dictionary = _sample_surface(point, normal, collider)
	var surface: TireSurface.Kind = sample.kind
	point = sample.point
	normal = sample.normal

	var paved: bool = surface == TireSurface.Kind.ASPHALT
	var threshold: float = settings.smoke_threshold if paved else min_slip
	var grip_factor: float = smoothstep(0.025, 0.65, load)
	var skid: float = smoothstep(threshold, maxf(settings.full_effect_slip, threshold + 0.1), slip_speed)
	var surface_effort: float = effort * 0.40
	if paved:
		surface_effort = effort * smoothstep(0.35, 1.0, effort) * 0.18
	var intensity: float = maxf(skid, surface_effort) * grip_factor
	if intensity <= 0.0:
		leave_ground(wheel)
		return

	if settings.particles_enabled and _particles != null:
		var road_wake: float = smoothstep(4.0, 32.0, velocity.length())
		_emit_particles(trail, surface, point, normal, velocity.slide(normal), intensity, road_wake, delta)
	if settings.marks_enabled and skid > 0.0:
		_add_mark(trail, point, normal, surface, skid * grip_factor)
	else:
		trail.has_point = false


func _sample_surface(point: Vector3, normal: Vector3, collider: CollisionObject3D) -> Dictionary:
	var surface: TireSurface.Kind = TireSurface.Kind.ASPHALT
	if is_instance_valid(collider):
		surface = collider.get_meta(TireSurface.SURFACE_KEY, TireSurface.Kind.ASPHALT)
	_surface_ray.from = point + normal * 0.24
	_surface_ray.to = point - normal * 0.04
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_surface_ray)
	if not hit.is_empty():
		surface = hit.collider.get_meta(TireSurface.SURFACE_KEY)
		point = hit.position
		normal = hit.normal
		if normal.dot(_surface_ray.from - point) < 0.0:
			normal = -normal
	return {"kind": surface, "point": point, "normal": normal}


func emit_contact_dust(
	point: Vector3, normal: Vector3, collider: CollisionObject3D, velocity: Vector3,
	strength: float, count: int, scrape: bool = false
) -> void:
	if _impact_particles == null or not settings.particles_enabled or not settings.impact_dust_enabled:
		return

	var sample: Dictionary = _sample_surface(point, normal, collider)
	point = sample.point
	normal = sample.normal
	var surface: TireSurface.Kind = sample.kind
	var tint: Color = settings.smoke_color if surface == TireSurface.Kind.ASPHALT else settings.dirt_color
	var density: float = settings.asphalt_density if surface == TireSurface.Kind.ASPHALT else settings.dirt_density
	if surface == TireSurface.Kind.GRASS:
		density = settings.grass_density
	var limit: int = mini(
		roundi(float(count) * density), mini(settings.impact_burst_particles, int(_impact_credit))
	)
	_impact_credit -= float(limit)
	var surface_velocity: Vector3 = velocity.slide(normal)
	for particle in limit:
		var scatter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		scatter = scatter.slide(normal)
		var grass: bool = surface == TireSurface.Kind.GRASS and randf() < 0.24
		var size: float = lerpf(0.74, settings.impact_cloud_size, strength) * settings.particle_size
		size *= randf_range(0.6, 1.3) * (0.75 if scrape else 1.0)
		var color: Color = tint
		color.a *= lerpf(0.6, 1.25, strength)
		if grass:
			color = settings.grass_color
			size *= 0.36
		var lift: float = lerpf(1.25, 4.0, strength) * randf_range(0.65, 1.3)
		var kick: Vector3 = surface_velocity * (0.30 if scrape else 0.15) + scatter * lerpf(1.8, 5.25, strength) + normal * lift
		_impact_particles.emit_particle(
			Transform3D(Basis.IDENTITY, point + normal * (0.07 + size * 0.18) + scatter * 0.30),
			kick, color, Color(0.0, float(grass), size, 0.0), EMIT_FLAGS
		)


func _emit_particles(
	trail: Trail, surface: TireSurface.Kind, point: Vector3, normal: Vector3,
	velocity: Vector3, intensity: float, wake: float, delta: float
) -> void:
	var density: float = settings.asphalt_density
	var tint: Color = settings.smoke_color
	if surface == TireSurface.Kind.DIRT:
		density = settings.dirt_density
		tint = settings.dirt_color
	elif surface == TireSurface.Kind.GRASS:
		density = settings.grass_density
		tint = settings.dirt_color

	var rate: float = settings.particles_per_second_per_tire * settings.dust_emission_multiplier
	rate *= density * pow(intensity, 0.59) * lerpf(0.86, 1.23, wake)
	# Count against the lifetime of the shared pool, even on the dustiest
	# surface. Drop excess credit instead of emitting a backlog in one frame.
	var share: float = float(_particles.amount) / (_particles.lifetime * _trails.size())
	trail.particle_credit += minf(rate, share) * delta
	var count: int = mini(int(trail.particle_credit), 8)
	trail.particle_credit = fmod(trail.particle_credit, 1.0)

	for particle in count:
		var grass: bool = surface == TireSurface.Kind.GRASS and randf() < 0.38
		var jitter := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
		var drift: Vector3 = velocity * lerpf(0.10, 0.22, intensity)
		drift += (jitter + normal * randf_range(0.7, 1.5)) * lerpf(0.5, 1.8, intensity)
		var size: float = lerpf(0.36, 1.12, intensity) * settings.particle_size * randf_range(0.8, 1.3)
		var color: Color = tint
		color.a *= lerpf(0.42, 0.95, intensity)
		if grass:
			size *= 0.42
			color = settings.grass_color

		_particles.emit_particle(
			Transform3D(Basis.IDENTITY, point + normal * (size * 0.25 + 0.06) + jitter * 0.09),
			drift, color, Color(0.0, float(grass), size, 0.0), EMIT_FLAGS
		)


func _add_mark(
	trail: Trail, point: Vector3, normal: Vector3, surface: TireSurface.Kind, intensity: float
) -> void:
	var color := Color(0.032, 0.029, 0.026, settings.mark_opacity * sqrt(intensity))
	if surface != TireSurface.Kind.ASPHALT:
		color = Color(0.24, 0.16, 0.10, color.a * 0.46)
	point += normal * 0.018
	var step: Vector3 = point - trail.last_point
	var distance: float = step.length()
	if trail.has_point and distance < settings.mark_spacing:
		return

	if trail.has_point and distance < 2.5 and trail.last_normal.dot(normal) > 0.75:
		var slot: int = (_first_mark + _mark_count) % _marks.size()
		var mark: Mark = _marks[slot]
		var width: float = settings.mark_width * 0.5
		var start_side: Vector3 = step.cross(trail.last_normal).normalized() * width
		var end_side: Vector3 = step.cross(normal).normalized() * width
		mark.a = trail.last_point - start_side
		mark.b = trail.last_point + start_side
		mark.c = point - end_side
		mark.d = point + end_side
		mark.start_color = trail.last_color
		mark.end_color = color
		mark.born = _time

		if _mark_count < _marks.size():
			_mark_count += 1
		else:
			_first_mark = (_first_mark + 1) % _marks.size()
	else:
		color.a = 0.0

	trail.last_point = point
	trail.last_normal = normal
	trail.last_color = color
	trail.has_point = true


func _redraw_marks() -> void:
	while _mark_count > 0 and _time - _marks[_first_mark].born >= settings.mark_lifetime:
		_first_mark = (_first_mark + 1) % _marks.size()
		_mark_count -= 1

	_mark_mesh.clear_surfaces()
	_had_marks = _mark_count > 0 and settings.marks_enabled
	if not _had_marks:
		return

	_mark_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mark_material)
	for i in _mark_count:
		var mark: Mark = _marks[(_first_mark + i) % _marks.size()]
		var fade: float = 1.0 - smoothstep(0.35, 1.0, (_time - mark.born) / settings.mark_lifetime)
		var start: Color = mark.start_color
		var finish: Color = mark.end_color
		start.a *= fade
		finish.a *= fade
		_add_vertex(mark.a, start)
		_add_vertex(mark.b, start)
		_add_vertex(mark.c, finish)
		_add_vertex(mark.b, start)
		_add_vertex(mark.d, finish)
		_add_vertex(mark.c, finish)
	_mark_mesh.surface_end()


func _add_vertex(position: Vector3, color: Color) -> void:
	_mark_mesh.surface_set_color(color)
	_mark_mesh.surface_add_vertex(position)
