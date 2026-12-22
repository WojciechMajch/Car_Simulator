class_name VehicleAttachments
extends Node3D
## Six armor sectors followed by three permanent mounts and one consumable plan.
signal changed
enum Mount { FRONT, REAR, LEFT_FRONT, LEFT_BACK, RIGHT_FRONT, RIGHT_BACK, BURNER, RACK, RAM, RELOAD }
const LABELS := ["Front plate", "Rear plate", "Left front plate", "Left rear plate",
	"Right front plate", "Right rear plate", "Flamethrower", "Spear rack", "Front ram", "Replacement spear"]
const MAX_SPEARS := 5
const PICKUP := preload("res://scenes/salvage/metal_scrap_pickup.tscn")
var car: RigidBody3D
var rules: AttachmentRules
var bounds: AABB
var plans: Dictionary[int, int] = {}
var models: Dictionary[int, MeshInstance3D] = {}
var armor: Dictionary[int, float] = {}
var spears: Array[MeshInstance3D] = []
var fuel := 0.0
var shop: ConstructionSite
var parked_at: Transform3D
var ram_cooldown := 0.0
var previous_velocity: Vector3
var _lock := false


func setup(vehicle: RigidBody3D, settings: AttachmentRules) -> void:
	name = "Attachments"
	car = vehicle
	rules = settings
	var shape := car.get_node("CollisionShape3D") as CollisionShape3D
	bounds = shape.transform * shape.shape.get_debug_mesh().get_aabb()
	car.add_child(self)
	set_physics_process(false)


func has_weapons() -> bool:
	return fitted(Mount.BURNER) or fitted(Mount.RACK)


func has_both_weapons() -> bool:
	return fitted(Mount.BURNER) and fitted(Mount.RACK)


func fitted(id: int) -> bool:
	return models.has(id) and not plans.has(id)


func cost(id: int) -> int:
	match id:
		Mount.BURNER: return rules.burner_cost
		Mount.RACK: return rules.rack_cost
		Mount.RAM: return rules.ram_cost
		Mount.RELOAD: return rules.spear_cost
	return rules.plate_cost


func parked(bay: ConstructionSite) -> bool:
	return is_instance_valid(bay) and not car.is_destroyed() and bay.contains_vehicle(car) \
		and car.linear_velocity.length() < 0.28 and car.angular_velocity.length() < 0.16


func valid_job() -> bool:
	if car.controls_enabled and (Input.is_action_pressed("accelerate") or Input.is_action_pressed("reverse")):
		return false
	return parked(shop) and car.global_position.distance_to(parked_at.origin) < 0.16 \
		and car.global_basis.z.dot(parked_at.basis.z) > 0.995


func plan(id: int, bay: ConstructionSite) -> bool:
	if not parked(bay) or (not plans.is_empty() and (shop != bay or not valid_job())):
		return false
	if id == Mount.RACK and fitted(id):
		id = Mount.RELOAD
	if id == Mount.RELOAD and (not fitted(Mount.RACK) or spears.size() >= MAX_SPEARS):
		return false
	if plans.is_empty():
		shop = bay
		parked_at = car.global_transform
	var added := false
	var slots := range(Mount.BURNER) if id == Mount.FRONT else [id]
	for slot: int in slots:
		if models.has(slot):
			continue
		plans[slot] = 0
		_make(slot)
		_set_ghost(slot, true)
		added = true
	if added:
		set_physics_process(true)
	return added


func _make(id: int) -> void:
	var center := bounds.get_center()
	var half := bounds.size * 0.5
	var at := center
	var model: MeshInstance3D
	var yaw := 0.0
	match id:
		Mount.BURNER:
			model = AttachmentArt.burner()
			at += Vector3(-half.x * 0.43, half.y + 0.34, -0.25)
		Mount.RACK:
			model = AttachmentArt.rack()
			at += Vector3(half.x * 0.44, half.y + 0.05, 0.18)
		Mount.RELOAD:
			model = AttachmentArt.spear()
			at = _spear_position(spears.size())
		Mount.RAM:
			model = AttachmentArt.ram(bounds.size.x * 1.05)
			at += Vector3(0, -half.y * 0.56, -half.z - 0.21)
		_:
			var end := id < 2
			var width := bounds.size.x * 0.87 if end else half.z * 0.81
			model = AttachmentArt.plate(width, bounds.size.y * 0.4)
			if end:
				var front := id == Mount.FRONT
				at.z += (-1 if front else 1) * (half.z + 0.025)
				yaw = 0 if front else PI
			else:
				var left := id < Mount.RIGHT_FRONT
				at.x += (-1 if left else 1) * (half.x + 0.035)
				at.z += half.z * (-0.44 if id % 2 == 0 else 0.44)
				yaw = PI / 2 if left else -PI / 2
			at.y -= half.y * 0.18
	add_child(model)
	model.position = at
	model.rotation.y = yaw
	models[id] = model
	if id == Mount.RACK:
		for i in MAX_SPEARS:
			_add_spear(AttachmentArt.spear())


func _spear_position(index: int) -> Vector3:
	return models[Mount.RACK].position + Vector3((index - 2) * 0.16, 0.12, 0)


func _add_spear(node: MeshInstance3D) -> void:
	if not node.get_parent():
		add_child(node)
	node.position = _spear_position(spears.size())
	spears.append(node)


func _set_ghost(id: int, enabled: bool) -> void:
	AttachmentArt.ghost(models[id], enabled)
	if id == Mount.RACK:
		for spear in spears:
			AttachmentArt.ghost(spear, enabled)


func contribute(id: int, bag: PlayerInventory) -> bool:
	if _lock or not plans.has(id) or not valid_job():
		return false
	for i in bag.slot_count:
		if bag.item_at(i) != ConstructionSite.SCRAP:
			continue
		_lock = true
		plans[id] += bag.remove(i, 1)
		if plans[id] >= cost(id):
			plans.erase(id)
			_set_ghost(id, false)
			_complete(id)
			changed.emit()
		_lock = false
		return true
	return false


func _complete(id: int) -> void:
	if id < Mount.BURNER:
		armor[id] = rules.plate_hp
	elif id == Mount.RELOAD:
		_add_spear(models[id])
		models.erase(id)
	elif id in [Mount.RACK, Mount.BURNER]:
		var foot := AttachmentArt.roof_mount()
		add_child(foot)
		foot.position = models[id].position
		foot.position.y = bounds.end.y
	elif id == Mount.RAM:
		var hitbox := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(bounds.size.x, 0.39, 0.43)
		hitbox.shape = box
		hitbox.position = models[id].position
		car.add_child(hitbox)
		car.max_contacts_reported = maxi(8, car.max_contacts_reported)
	set_physics_process(not plans.is_empty() or fitted(Mount.RAM))


func _physics_process(delta: float) -> void:
	previous_velocity = car.linear_velocity
	ram_cooldown = maxf(0, ram_cooldown - delta)
	if not plans.is_empty() and not valid_job():
		cancel_jobs()


func cancel_jobs() -> void:
	var count := 0
	for id: int in plans:
		count += plans[id]
		models[id].queue_free()
		models.erase(id)
		if id == Mount.RACK:
			while not spears.is_empty():
				spears.pop_back().queue_free()
	plans.clear()
	set_physics_process(fitted(Mount.RAM))
	var space := get_world_3d().direct_space_state
	for i in count:
		var side := 1.0 if i % 2 else -1.0
		var row := floori(i / 12.0)
		var offset := Vector3(side * (bounds.size.x / 2 + 0.65 + row * 0.45), 0, (floori(i / 2.0) % 6 - 2.5) * 0.55)
		var point := to_global(bounds.get_center()) + car.global_basis.z.slide(Vector3.UP).normalized() * offset.z
		point += car.global_basis.x.slide(Vector3.UP).normalized() * offset.x
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point - Vector3.UP * 1500, 1, [car.get_rid()])
		var hit := space.intersect_ray(query)
		var drop := PICKUP.instantiate() as MetalScrapPickup
		drop.model_variant = i % 6
		car.get_parent().add_child(drop)
		drop.global_position = hit.get("position", point) + Vector3.UP * 0.05
		drop.add_to_group(&"attachment_refunds")


func absorb(amount: float, point: Vector3) -> float:
	var p := (to_local(point) - bounds.get_center()) / bounds.size
	if absf(p.y) > 0.37 and maxf(absf(p.x), absf(p.z)) < 0.4:
		return amount
	var id := Mount.FRONT if p.z < 0 else Mount.REAR
	if absf(p.x) > absf(p.z):
		id = Mount.LEFT_FRONT if p.x < 0 else Mount.RIGHT_FRONT
		if p.z > 0:
			id += 1
	if not armor.has(id):
		return amount
	var spent := minf(armor[id], amount)
	armor[id] -= spent
	_weather(id)
	if armor[id] <= 0:
		var plate := models[id]
		armor.erase(id)
		models.erase(id)
		var shape := BoxShape3D.new()
		shape.size = plate.mesh.get_aabb().size
		var damage := car.get_node("VehicleDamage") as VehicleDamage
		var debris := damage._debris(car.get_parent(), plate.global_position, shape, 11)
		debris.global_basis = plate.global_basis
		plate.reparent(debris, true)
		debris.linear_velocity = car.linear_velocity - debris.global_basis.z * 2.8
		debris.angular_velocity = Vector3(2, 1, 3)
	changed.emit()
	return amount - spent


func _weather(id: int) -> void:
	var wear := 1.0 - armor[id] / rules.plate_hp
	var mat := models[id].material_override as StandardMaterial3D
	mat.albedo_color = Color.WHITE.lerp(Color("683324"), wear)
	models[id].rotation.z = 0.16 * wear
	models[id].scale.y = 1.0 - wear * 0.22


func ram_contact(state: PhysicsDirectBodyState3D) -> void:
	if not fitted(Mount.RAM) or ram_cooldown > 0 or car.is_destroyed():
		return
	for i in state.get_contact_count():
		var victim := state.get_contact_collider_object(i) as RigidBody3D
		if not victim or not victim.has_method("apply_damage"):
			continue
		var point := state.get_contact_collider_position(i)
		var normal := state.get_contact_local_normal(i)
		var forward := -state.transform.basis.z
		var local := state.transform.affine_inverse() * point
		if local.z > bounds.position.z + 0.32 or -normal.dot(forward) < 0.65:
			continue
		var speed := minf(previous_velocity.dot(forward), -(previous_velocity - victim.linear_velocity).dot(normal)
			+ state.get_contact_impulse(i).length() / victim.mass)
		if speed <= rules.ram_min_speed:
			continue
		var reduced := car.mass * victim.mass / (car.mass + victim.mass)
		var magnitude := reduced * minf(speed - rules.ram_min_speed, 32) * rules.ram_multiplier
		var push := (forward * 0.74 - normal * 0.26 + Vector3.UP * 0.32).normalized() * magnitude
		victim.apply_impulse(push, point - victim.global_position - Vector3.UP * 0.28)
		state.apply_impulse(-push * 0.23, point - state.transform.origin)
		ram_cooldown = 0.55
		return


func snapshot() -> Dictionary:
	return {"armor": armor.duplicate(), "ram": fitted(Mount.RAM), "burner": fitted(Mount.BURNER),
		"fuel": fuel, "rack": fitted(Mount.RACK), "rounds": spears.size() if fitted(Mount.RACK) else 0}


func restore(data: Dictionary) -> void:
	if not models.is_empty():
		return
	for id: int in data.get("armor", {}):
		if id >= 0 and id < Mount.BURNER and data.armor[id] > 0:
			_make(id)
			armor[id] = minf(data.armor[id], rules.plate_hp)
			_weather(id)
	for id: int in [Mount.BURNER, Mount.RACK, Mount.RAM]:
		if data.get(["burner", "rack", "ram"][id - Mount.BURNER], false):
			_make(id)
			_complete(id)
	if fitted(Mount.BURNER):
		fuel = clampf(data.get("fuel", 0), 0, rules.capacity_liters)
	while spears.size() > maxi(0, data.get("rounds", 0)):
		spears.pop_back().queue_free()
