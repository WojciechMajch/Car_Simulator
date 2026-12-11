class_name VehicleContactDust
extends RefCounted
## Buffers chassis collisions from the integrator and suspension touches from
## the tire pass. Coalesce each contact manifold into one burst and rearm
## when the chassis separates or strikes a different face.

class Impact:
	var point: Vector3
	var normal: Vector3
	var collider: CollisionObject3D
	var velocity: Vector3
	var strength: float = 0.0

	func record(
		at: Vector3, contact_normal: Vector3, body: CollisionObject3D,
		contact_velocity: Vector3, value: float
	) -> void:
		point = at
		normal = contact_normal
		collider = body
		velocity = contact_velocity
		strength = value


var effects: TireEffects
var _air_time: float = 0.0
var _impact_wait: float = 0.0
var _scrape_wait: float = 0.0
var _supported: bool = false
var _chassis_on_ground: bool = false
var _had_chassis_contact: bool = false
var _fresh_contact: bool = false
var _crash_face: Vector3
var _last_impact_face: Vector3
var _crash := Impact.new()
var _scrape := Impact.new()
var _landings: Array[Impact] = [Impact.new(), Impact.new(), Impact.new(), Impact.new()]


func reset() -> void:
	_air_time = 0.0
	_chassis_on_ground = false
	_had_chassis_contact = false
	_fresh_contact = false
	_last_impact_face = Vector3.ZERO
	_crash.strength = 0.0
	_scrape.strength = 0.0
	_impact_wait = 0.0
	_scrape_wait = 0.0
	begin_wheels()


func begin_wheels() -> void:
	_supported = false
	for landing: Impact in _landings:
		landing.strength = 0.0


func record_wheel(
	index: int, point: Vector3, normal: Vector3, collider: CollisionObject3D,
	velocity: Vector3, relative_load: float
) -> void:
	_supported = true
	var settings: TireEffectSettings = effects.settings
	if _air_time < settings.minimum_air_time:
		return

	var hitting_speed: float = -velocity.dot(normal)
	if hitting_speed >= settings.landing_speed_threshold:
		var severity: float = hitting_speed * sqrt(clampf(relative_load, 0.25, 4.0))
		_landings[index].record(point, normal, collider, velocity, severity)


func record_chassis(state: PhysicsDirectBodyState3D, mass: float) -> void:
	_scrape.strength = 0.0
	_chassis_on_ground = false
	var accumulated: float = 0.0
	var largest: float = 0.0
	var strongest_index: int = -1
	var tipped: bool = state.transform.basis.y.dot(Vector3.UP) < 0.68

	for index in state.get_contact_count():
		# Jolt reports the contact normal and collider position in world axes.
		var normal: Vector3 = state.get_contact_local_normal(index)
		var impulse: float = absf(state.get_contact_impulse(index).dot(normal)) / mass
		if impulse <= 0.005:
			continue

		var relative_velocity: Vector3 = (
			state.get_contact_local_velocity_at_position(index)
			- state.get_contact_collider_velocity_at_position(index)
		)
		var closing: float = -relative_velocity.dot(normal)
		if impulse > largest:
			largest = impulse
			strongest_index = index
		accumulated += impulse

		if normal.y < 0.30:
			continue

		_chassis_on_ground = true
		var sliding: float = relative_velocity.slide(normal).length()
		if tipped and sliding > _scrape.strength and (closing < 2.0 or impulse <= 0.35):
			_scrape.record(
				state.get_contact_collider_position(index), normal,
				state.get_contact_collider_object(index) as CollisionObject3D, relative_velocity, sliding
			)

	var has_contact: bool = strongest_index >= 0
	if has_contact and accumulated > _crash.strength:
		var index: int = strongest_index
		var normal: Vector3 = state.get_contact_local_normal(index)
		var velocity: Vector3 = (
			state.get_contact_local_velocity_at_position(index)
			- state.get_contact_collider_velocity_at_position(index)
		)
		_crash.record(
			state.get_contact_collider_position(index), normal,
			state.get_contact_collider_object(index) as CollisionObject3D, velocity, accumulated
		)
		_fresh_contact = not _had_chassis_contact
		_crash_face = state.transform.basis.transposed() * normal
	_had_chassis_contact = has_contact


func flush(delta: float) -> void:
	var settings: TireEffectSettings = effects.settings
	_impact_wait = maxf(0.0, _impact_wait - delta)
	_scrape_wait = maxf(0.0, _scrape_wait - delta)
	var different_face: bool = _last_impact_face.dot(_crash_face) < 0.72
	var rearmed: bool = (_fresh_contact or different_face) and _impact_wait <= settings.impact_interval - 0.047
	if _crash.strength >= settings.impact_velocity_threshold and (_impact_wait <= 0.0 or rearmed):
		var strength: float = smoothstep(
			settings.impact_velocity_threshold, settings.impact_velocity_threshold + 8.0, _crash.strength
		)
		var count: int = roundi(lerpf(settings.impact_burst_particles * 0.28, settings.impact_burst_particles, strength))
		_emit(_crash, strength, count)
		_last_impact_face = _crash_face
		_impact_wait = settings.impact_interval
	elif _supported and _impact_wait <= 0.0:
		_emit_landing(settings)

	if _scrape_wait <= 0.0 and _scrape.strength > settings.scrape_speed_threshold:
		var scrub: float = smoothstep(settings.scrape_speed_threshold, 26.0, _scrape.strength)
		var count: int = roundi(lerpf(settings.scrape_particles_per_burst * 0.40, settings.scrape_particles_per_burst, scrub))
		_emit(_scrape, scrub, count, true)
		_scrape_wait = settings.scrape_interval

	_air_time = 0.0 if _supported or _chassis_on_ground else _air_time + delta
	_crash.strength = 0.0
	_scrape.strength = 0.0
	_fresh_contact = false


func _emit_landing(settings: TireEffectSettings) -> void:
	var peak: float = 0.0
	var contacts: int = 0
	for landing: Impact in _landings:
		if landing.strength > 0.0:
			peak = maxf(peak, landing.strength)
			contacts += 1
	if contacts == 0:
		return

	var strength: float = smoothstep(
		settings.landing_speed_threshold, settings.landing_speed_threshold + 8.0, peak
	)
	var count: int = roundi(lerpf(
		settings.impact_burst_particles * 0.30, settings.impact_burst_particles, strength
	) / contacts)
	for landing: Impact in _landings:
		if landing.strength > 0.0:
			_emit(landing, strength, count)
	_impact_wait = settings.impact_interval


func _emit(contact: Impact, strength: float, count: int, scrape: bool = false) -> void:
	effects.emit_contact_dust(
		contact.point, contact.normal, contact.collider, contact.velocity, strength, count, scrape
	)
