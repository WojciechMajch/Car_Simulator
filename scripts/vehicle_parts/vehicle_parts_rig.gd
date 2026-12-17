class_name VehiclePartsRig
extends Node3D
## Where a vehicle's engine parts are and how they show: the engine model's
## meshes per slot (a generated box when a part has no mesh, e.g. the battery),
## or, without an engine model, a grid of part icons over the front of the car.
## One aimable VehiclePartTarget per slot, active while the hood (or the
## service point) is open. Fitted parts show, missing ones hide.

const NODE_NAME: StringName = &"PartsRig"
const TARGET_LAYER: int = ItemPickup.QUERY_LAYER
const MIN_TARGET_SIZE: float = 0.14

var state: VehiclePartsState
var service: VehiclePartsService
## The real hood, or a VehicleServicePoint made for this vehicle.
var access: VehicleHood
var uses_engine_model: bool = false
var targets: Dictionary = {}
var _visuals: Dictionary = {}
var _highlighted: StringName = &""
var _open: bool = false
var _glow: StandardMaterial3D
var _ghost: StandardMaterial3D


static func of(vehicle: Node) -> VehiclePartsRig:
	return vehicle.get_node_or_null(NodePath(String(NODE_NAME))) as VehiclePartsRig if vehicle != null else null


func build(vehicle: Node3D, parts_state: VehiclePartsState, owner_service: VehiclePartsService) -> void:
	state = parts_state
	service = owner_service
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.albedo_color = Color(1.0, 0.78, 0.35, 0.35)
	_glow.no_depth_test = true
	_ghost = StandardMaterial3D.new()
	_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.albedo_color = Color(0.75, 0.9, 1.0, 0.3)
	_ghost.no_depth_test = true
	var to_vehicle: Transform3D = vehicle.global_transform.affine_inverse()
	var body: AABB = _body_bounds(vehicle, to_vehicle)
	access = _find_hood(vehicle)
	if access == null:
		var point := VehicleServicePoint.new()
		point.name = "ServicePoint"
		point.position = Vector3(body.get_center().x, body.position.y + body.size.y * 0.5, body.position.z - 0.5)
		vehicle.add_child(point)
		access = point
	var engine_meshes: Array[MeshInstance3D] = _engine_meshes(vehicle)
	uses_engine_model = not engine_meshes.is_empty()
	var engine_bounds := AABB()
	for mesh: MeshInstance3D in engine_meshes:
		var box: AABB = to_vehicle * mesh.global_transform * mesh.get_aabb()
		engine_bounds = box if engine_bounds.size == Vector3.ZERO else engine_bounds.merge(box)
	var slots: Array[VehiclePartSlot] = state.get_slots()
	for index in slots.size():
		var slot: VehiclePartSlot = slots[index]
		var visuals: Array[GeometryInstance3D] = []
		var bounds := AABB()
		if uses_engine_model:
			for mesh: MeshInstance3D in engine_meshes:
				if slot.matches(String(mesh.name)):
					visuals.append(mesh)
					var box: AABB = to_vehicle * mesh.global_transform * mesh.get_aabb()
					bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
			if visuals.is_empty():
				var made: GeometryInstance3D = _make_box(slot, _free_spot(slot, engine_bounds, engine_meshes, to_vehicle))
				visuals.append(made)
				bounds = AABB(made.position - slot.box_size * 0.5, slot.box_size)
		else:
			var made: GeometryInstance3D = _make_icon(slot, _grid_spot(index, body))
			visuals.append(made)
			bounds = AABB(made.position - Vector3.ONE * 0.15, Vector3.ONE * 0.3)
		_visuals[slot.id] = visuals
		targets[slot.id] = _make_target(slot, bounds)
	state.changed.connect(_refresh)
	_refresh(&"")
	_set_open(false)


func is_open() -> bool:
	return is_instance_valid(access) and access.is_open


## World position of a slot's target.
func slot_position(id: StringName) -> Vector3:
	var target: VehiclePartTarget = targets.get(id)
	return target.global_position if target != null else global_position


func highlight(id: StringName) -> void:
	if not is_open():
		id = &""
	if id == _highlighted:
		return
	_highlighted = id
	_refresh(&"")


func _physics_process(_delta: float) -> void:
	if is_open() != _open:
		_set_open(not _open)


func _set_open(value: bool) -> void:
	_open = value
	for target: VehiclePartTarget in targets.values():
		target.collision_layer = TARGET_LAYER if value else 0
	if not uses_engine_model:
		for visuals: Array in _visuals.values():
			for visual: GeometryInstance3D in visuals:
				visual.visible = value
	if not value:
		_highlighted = &""
		_refresh(&"")


func _refresh(_id: StringName) -> void:
	for id: StringName in _visuals:
		var fitted: bool = state.has_part(id)
		var aimed: bool = id == _highlighted
		for visual: GeometryInstance3D in _visuals[id]:
			if uses_engine_model:
				visual.visible = fitted or aimed
			else:
				visual.visible = _open
			visual.material_overlay = (_glow if fitted else _ghost) if aimed else null
			if visual is Sprite3D:
				(visual as Sprite3D).modulate = Color.WHITE if fitted else Color(0.6, 0.6, 0.6, 0.35)


func _make_target(slot: VehiclePartSlot, bounds: AABB) -> VehiclePartTarget:
	var target := VehiclePartTarget.new()
	target.name = "Slot_%s" % slot.id
	target.rig = self
	target.slot_id = slot.id
	target.collision_layer = 0
	target.collision_mask = 0
	target.monitoring = false
	target.position = bounds.get_center()
	var shape := BoxShape3D.new()
	shape.size = bounds.size.max(Vector3.ONE * MIN_TARGET_SIZE)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	target.add_child(collider)
	add_child(target)
	return target


func _make_box(slot: VehiclePartSlot, at: Vector3) -> GeometryInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = slot.box_size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.13, 0.13, 0.14)
	material.roughness = 0.6
	mesh.material = material
	var node := MeshInstance3D.new()
	node.name = "Generated_%s" % slot.id
	node.mesh = mesh
	node.position = at
	add_child(node)
	# Terminals on top so it reads as a battery.
	for side: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.018
		post_mesh.bottom_radius = 0.018
		post_mesh.height = 0.04
		var post_material := StandardMaterial3D.new()
		post_material.albedo_color = Color(0.75, 0.2, 0.15) if side > 0.0 else Color(0.2, 0.2, 0.22)
		post_mesh.material = post_material
		post.mesh = post_mesh
		post.position = Vector3(side * slot.box_size.x * 0.3, slot.box_size.y * 0.5 + 0.02, 0)
		node.add_child(post)
	return node


func _make_icon(slot: VehiclePartSlot, at: Vector3) -> GeometryInstance3D:
	var sprite := Sprite3D.new()
	sprite.name = "Icon_%s" % slot.id
	sprite.texture = slot.item.icon if slot.item != null else null
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 0.28 / 128.0
	sprite.no_depth_test = true
	sprite.position = at
	add_child(sprite)
	return sprite


## Without an engine model: a 3 x 3 grid over the front of the car.
func _grid_spot(index: int, body: AABB) -> Vector3:
	var column: int = index % 3
	var row: int = index / 3
	return Vector3(body.get_center().x + (column - 1) * 0.42,
		body.position.y + body.size.y * 0.62,
		body.position.z + 0.55 + row * 0.38)


## A place for a part without a mesh: beside the radiator, on the side with
## the least engine in the way.
func _free_spot(slot: VehiclePartSlot, engine: AABB, meshes: Array[MeshInstance3D], to_vehicle: Transform3D) -> Vector3:
	var radiator := AABB()
	for mesh: MeshInstance3D in meshes:
		if String(mesh.name).matchn("radiator"):
			radiator = to_vehicle * mesh.global_transform * mesh.get_aabb()
	var front: float = signf(radiator.get_center().z - engine.get_center().z) if radiator.size != Vector3.ZERO else -1.0
	var z: float = (radiator.get_center().z if radiator.size != Vector3.ZERO else engine.position.z) - front * (radiator.size.z * 0.5 + slot.box_size.z * 0.5 + 0.1)
	var y: float = engine.position.y + engine.size.y * 0.45
	var best := Vector3(engine.end.x - slot.box_size.x * 0.5 - 0.03, y, z)
	var best_clear: float = -INF
	for side: float in [-1.0, 1.0]:
		var x: float = engine.get_center().x + side * (engine.size.x * 0.5 - slot.box_size.x * 0.5 - 0.03)
		var spot := Vector3(x, y, z)
		var clear: float = INF
		for mesh: MeshInstance3D in meshes:
			var box: AABB = to_vehicle * mesh.global_transform * mesh.get_aabb()
			clear = minf(clear, box.get_center().distance_to(spot))
		if clear > best_clear:
			best_clear = clear
			best = spot
	return best


func _find_hood(vehicle: Node) -> VehicleHood:
	for child: Node in vehicle.get_children():
		if child is VehicleHood:
			return child
	return null


func _engine_meshes(vehicle: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	var mount: Node = vehicle.find_child("EngineMount", true, false)
	if mount == null:
		return meshes
	for node: Node in mount.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	return meshes


func _body_bounds(vehicle: Node, to_vehicle: Transform3D) -> AABB:
	var bounds := AABB()
	var model: Node = vehicle.get_node_or_null(^"car_model")
	if model == null:
		return AABB(Vector3(-0.9, 0, -2.2), Vector3(1.8, 1.4, 4.4))
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.is_visible_in_tree():
			continue
		var box: AABB = to_vehicle * mesh.global_transform * mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	return bounds
