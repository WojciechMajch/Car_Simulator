class_name ConstructionSite
extends StaticBody3D

enum Piece { BENCH, SHOP, PUMP, WALL, DOOR }
const NAMES := ["Workbench", "Workshop", "Oil Pump", "Wall", "Doorway"]
const DESCRIPTIONS := [
	"Crafting station with a salvaged tool rack.",
	"Drive in to inspect and replace vehicle parts.",
	"Extract and store crude oil automatically.",
	"Reinforced scrap panels. Snaps at either end.",
	"Twin sliding doors in a reinforced frame."
]
const COST := [5, 25, 20, 3, 4]
const BAY_SCALE := Vector3(0.9, 1, 0.875)
const SIZE := [Vector3(2, 1.52, 0.9), Vector3(9, 4.6, 12) * BAY_SCALE, Vector3(9.6, 7.3, 2.4),
	Vector3(3, 2.3, 0.2), Vector3(3, 2.3, 0.2)]
const PLAN := 1 << 22
const SCRAP = preload("res://resources/items/metal_scrap.tres")
const OIL = preload("res://resources/items/crude_oil.tres")
const CAPACITY := 20
const SECONDS_PER_UNIT := 30.0

var kind: Piece
var paid := 0
var stored := 0
var seconds := 0.0
var opened := false
var material := StandardMaterial3D.new()
var model: Node3D
var reservation: CollisionShape3D
var shutters: Array[CollisionShape3D] = []
var motion: Tween
var busy := false


func setup(value: Piece) -> void:
	kind = value
	collision_layer = 0
	collision_mask = 0
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	model = ConstructionArt.model(kind, material)
	if kind == Piece.SHOP:
		model.scale = BAY_SCALE
	add_child(model)


func complete() -> bool:
	return paid == COST[kind]


func is_panel() -> bool:
	return kind in [Piece.WALL, Piece.DOOR]


func reserve() -> void:
	add_to_group(&"construction_sites")
	material.albedo_color = Color(1, 0.68, 0.27, 0.43)
	collision_layer = PLAN
	var size: Vector3 = SIZE[kind]
	reservation = _box(size, Vector3.UP * size.y / 2)
	if complete():
		_finish()


func clear() -> bool:
	var size: Vector3 = SIZE[kind]
	return not _blocked(size - Vector3(0.026, 0.025, 0.026), Vector3.UP * size.y / 2)


func _blocked(size: Vector3, offset: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = global_transform.translated_local(offset)
	query.collision_mask = 1 | PLAN
	query.exclude = [get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(query):
		if not hit.collider.has_meta(TireSurface.SURFACE_KEY):
			return true
	return false


func contribute(bag: PlayerInventory) -> String:
	if busy or complete() or is_queued_for_deletion():
		return "Construction unavailable"
	if paid + 1 == COST[kind] and not clear():
		return "Clear the site before the final delivery"
	for i in bag.slot_count:
		if bag.item_at(i) == SCRAP:
			busy = true
			paid += bag.remove(i, 1)
			if complete():
				_finish()
			busy = false
			return ""
	return "Bring more Metal Scrap"


func cancel(bag: PlayerInventory) -> String:
	if busy or complete() or is_queued_for_deletion():
		return "Cannot cancel"
	busy = true
	if paid > 0 and not bag.try_add(SCRAP, paid):
		busy = false
		return "Make space for %d Metal Scrap first" % paid
	paid = 0
	queue_free()
	return ""


func _box(size: Vector3, center: Vector3) -> CollisionShape3D:
	if kind == Piece.SHOP and reservation != null:
		size *= BAY_SCALE
		center *= BAY_SCALE
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	add_child(collider)
	return collider


func _finish() -> void:
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.86
	collision_layer = 1
	if kind in [Piece.WALL, Piece.BENCH]:
		return
	reservation.disabled = true
	match kind:
		Piece.SHOP:
			# Preserve the drive aisle against later placements without blocking cars.
			var bay := StaticBody3D.new()
			bay.collision_layer = PLAN
			bay.collision_mask = 0
			add_child(bay)
			reservation.reparent(bay, false)
			reservation.disabled = false
			for side in [-1, 1]:
				_box(Vector3(0.25, 4.4, 12), Vector3(side * 4.375, 2.2, 0))
				var lamp := OmniLight3D.new()
				lamp.position = Vector3(0, 3.93, side * 3) * BAY_SCALE
				lamp.light_color = Color("ffe6af")
				lamp.omni_range = 6.5
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = 26
				add_child(lamp)
			_box(Vector3(9, 0.4, 12), Vector3(0, 4.4, 0))
			_box(Vector3(9, 4.4, 0.2), Vector3(0, 2.2, -5.9))
			_box(Vector3(3, 1.6, 1), Vector3(-2.7, 0.8, -5.25))
			_box(Vector3(1, 2, 1), Vector3(3.5, 1, -5.2))
			_box(Vector3(0.7, 1.4, 0.8), Vector3(3.9, 0.7, 5.3))
		Piece.PUMP:
			_box(Vector3(9, 0.4, 2.4), Vector3(0, 0.2, 0))
			_box(Vector3(2.2, 4.8, 0.7), Vector3(0, 2.8, 0))
			_box(Vector3(2.8, 2.4, 1.8), Vector3(-3.1, 1.2, 0))
			_box(Vector3(1, 1.8, 1), Vector3(4.3, 0.9, 0))
			model.set_process(stored < CAPACITY)
		Piece.DOOR:
			_box(Vector3(1.5, 0.21, 0.2), Vector3(0, 2.195, 0))
			for side in [-1, 1]:
				_box(Vector3(0.75, 2.3, 0.2), Vector3(side * 1.125, 1.15, 0))
				var leaf := _box(Vector3(0.75, 2.09, 0.1), Vector3(side * (1.125 if opened else 0.375), 1.045, 0.12))
				var display := ConstructionArt.shutter(side)
				display.material_override = material
				leaf.add_child(display)
				shutters.append(leaf)


func toggle() -> bool:
	if kind != Piece.DOOR or not complete() or (motion and motion.is_running()):
		return false
	if opened and _blocked(Vector3(1.49, 2.06, 0.4), Vector3(0, 1.05, 0.1)):
		return false
	opened = not opened
	motion = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for leaf in shutters:
		motion.tween_property(leaf, "position:x", signf(leaf.position.x) * (1.125 if opened else 0.375), 0.48).set_trans(Tween.TRANS_SINE)
	return true


func produce(delta: float) -> bool:
	if stored >= CAPACITY:
		return false
	seconds += delta
	var units := floori(seconds / SECONDS_PER_UNIT)
	if units == 0:
		return false
	stored = mini(CAPACITY, stored + units)
	seconds = fmod(seconds, SECONDS_PER_UNIT)
	if stored == CAPACITY:
		model.set_process(false)
		seconds = 0
	return true


func collect(bag: PlayerInventory) -> String:
	if busy or not complete() or kind != Piece.PUMP or stored == 0:
		return "No oil ready"
	var amount := mini(stored, bag.space_for(OIL))
	busy = true
	if amount == 0 or not bag.try_add(OIL, amount):
		busy = false
		return "Inventory full"
	stored -= amount
	model.set_process(true)
	busy = false
	return "Collected %d Crude Oil" % amount


func contains_vehicle(car: Node3D) -> bool:
	if kind != Piece.SHOP or not complete() or not is_instance_valid(car) or car.is_queued_for_deletion():
		return false
	var body := car.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body == null or body.disabled or body.shape == null:
		return false
	var bounds := body.shape.get_debug_mesh().get_aabb()
	var local := global_transform.affine_inverse() * body.global_transform * bounds
	return AABB(Vector3(-4.25, -0.45, -5.8) * BAY_SCALE, Vector3(8.5, 4.65, 11.8) * BAY_SCALE).encloses(local)
