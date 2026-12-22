class_name VehiclePartsRig
extends Node3D
## Where a vehicle's engine parts are and how they show: the engine model's
## meshes per slot (a generated box as fallback when a model has no mesh for a part),
## or, without an engine model, a grid of part icons over the front of the car.
## One aimable VehiclePartTarget per slot, active while the hood (or the
## service point) is open. While open, empty slots show as a pulsing ghost
## with a floating label (green if the held part fits, grey if not), worn parts
## are marked yellow / red; closed, nothing of this shows.

const NODE_NAME: StringName = &"PartsRig"
const TARGET_LAYER: int = ItemPickup.QUERY_LAYER
const MIN_TARGET_SIZE: float = 0.14
## Below these a fitted part is marked yellow / red.
const WORN_CONDITION: float = 30.0
const BAD_CONDITION: float = 10.0

enum Tint { MISSING, FITS, OTHER }
const TINT_COLORS: Array[Color] = [Color(1.0, 0.42, 0.18), Color(0.35, 1.0, 0.45), Color(0.62, 0.62, 0.6)]
const WORN_COLOR := Color(1.0, 0.82, 0.2, 0.3)
const BAD_COLOR := Color(1.0, 0.22, 0.12, 0.3)

var state: VehiclePartsState
var service: VehiclePartsService
## The real hood, or a VehicleServicePoint made for this vehicle.
var access: VehicleHood
var uses_engine_model: bool = false
var targets: Dictionary = {}
## Floating "name - MISSING" label per slot, shown while open and empty.
var labels: Dictionary = {}
var _visuals: Dictionary = {}
var _original_overrides: Dictionary = {}
var _highlighted: StringName = &""
var _focus: StringName = &""
var _held: ItemDefinition
var _open: bool = false
var _glow: StandardMaterial3D
var _fills: Array[StandardMaterial3D] = []
var _outlines: Array[StandardMaterial3D] = []
var _worn: StandardMaterial3D
var _bad: StandardMaterial3D
var _starter: AudioStreamPlayer3D
var _vehicle: Node3D
var _body: AABB
## The whole engine as one hold target (pull it out, or put one in).
var engine_target: VehicleEngineTarget
## Nodes made for the current engine's slots, freed when the engine changes.
var _slot_nodes: Array[Node] = []


static func of(vehicle: Node) -> VehiclePartsRig:
	return vehicle.get_node_or_null(NodePath(String(NODE_NAME))) as VehiclePartsRig if vehicle != null else null


func build(vehicle: Node3D, parts_state: VehiclePartsState, owner_service: VehiclePartsService) -> void:
	state = parts_state
	service = owner_service
	_vehicle = vehicle
	_make_materials()
	var to_vehicle: Transform3D = vehicle.global_transform.affine_inverse()
	_body = _body_bounds(vehicle, to_vehicle)
	access = _find_hood(vehicle)
	if access == null:
		var point := VehicleServicePoint.new()
		point.name = "ServicePoint"
		point.position = Vector3(_body.get_center().x, _body.position.y + _body.size.y * 0.5, _body.position.z - 0.5)
		vehicle.add_child(point)
		access = point
	var engine_bounds: AABB = build_slots()
	_starter = AudioStreamPlayer3D.new()
	_starter.name = "StarterSound"
	_starter.position = access.position
	_starter.max_distance = 30.0
	_starter.bus = &"Engine"
	add_child(_starter)
	var smoke := VehiclePartsSmoke.new()
	smoke.name = VehiclePartsSmoke.NODE_NAME
	vehicle.add_child(smoke)
	smoke.build(state, self, engine_bounds, _body)
	state.changed.connect(_refresh)
	_refresh(&"")
	_set_open(false)


## Makes the targets, labels and visuals of the current engine's slots and the
## engine target; returns the engine's bounds (vehicle space). Called again by
## VehiclePartsService after an engine was pulled or put in.
func build_slots() -> AABB:
	clear_slots()
	var to_vehicle: Transform3D = _vehicle.global_transform.affine_inverse()
	var engine_meshes: Array[MeshInstance3D] = _engine_meshes(_vehicle)
	uses_engine_model = not engine_meshes.is_empty() or not state.has_engine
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
			var matching: Array[MeshInstance3D] = []
			for mesh: MeshInstance3D in engine_meshes:
				if slot.matches(String(mesh.name)):
					matching.append(mesh)
			if slot.unit > 0:
				# One mesh per cylinder: the n-th by name.
				matching.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name).naturalnocasecmp_to(String(b.name)) < 0)
				var unit_mesh: MeshInstance3D = matching[slot.unit - 1] if slot.unit <= matching.size() else null
				matching.clear()
				if unit_mesh != null:
					matching.append(unit_mesh)
			for mesh: MeshInstance3D in matching:
				visuals.append(mesh)
				_original_overrides[mesh] = mesh.material_override
				var box: AABB = to_vehicle * mesh.global_transform * mesh.get_aabb()
				bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
			if visuals.is_empty():
				var made: GeometryInstance3D = _make_box(slot, _free_spot(slot, engine_bounds, engine_meshes, to_vehicle))
				visuals.append(made)
				_original_overrides[made] = null
				bounds = AABB(made.position - slot.box_size * 0.5, slot.box_size)
		else:
			var made: GeometryInstance3D = _make_icon(slot, _grid_spot(index, slots.size(), _body))
			visuals.append(made)
			bounds = AABB(made.position - Vector3.ONE * 0.15, Vector3.ONE * 0.3)
		_visuals[slot.id] = visuals
		targets[slot.id] = _make_target(slot, bounds)
		labels[slot.id] = _make_label(slot, bounds, index)
	var mount: VehicleEngineMount = VehiclePartsService.mount_of(_vehicle)
	if mount != null:
		var area: AABB = engine_bounds if engine_bounds.size != Vector3.ZERO else bay_bounds()
		if area.size != Vector3.ZERO:
			engine_target = _make_engine_target(area)
	if _open:
		_set_open(true)
	return engine_bounds


## Frees what build_slots made for the previous engine.
func clear_slots() -> void:
	for node: Node in _slot_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_slot_nodes.clear()
	for id: StringName in _visuals:
		for visual: GeometryInstance3D in _visuals[id]:
			if is_instance_valid(visual) and visual.get_parent() != self:
				visual.material_override = _original_overrides.get(visual)
				visual.material_overlay = null
	_visuals.clear()
	_original_overrides.clear()
	targets.clear()
	labels.clear()
	engine_target = null
	_highlighted = &""
	_focus = &""


## The EngineBay box in vehicle space (zero size without a bay marker).
func bay_bounds() -> AABB:
	var bay := _vehicle.find_child("EngineBay", true, false) as VehicleEngineBay
	if bay == null:
		return AABB()
	var to_vehicle: Transform3D = _vehicle.global_transform.affine_inverse()
	return to_vehicle * (bay.get_parent() as Node3D).global_transform * bay.bounds()


func is_open() -> bool:
	return is_instance_valid(access) and access.is_open


## World position of a slot's target.
func slot_position(id: StringName) -> Vector3:
	var target: VehiclePartTarget = targets.get(id)
	return target.global_position if target != null else global_position


## The slot the player aims at (glows).
## `id` VehicleEngineTarget.SLOT_ID highlights the whole engine.
func highlight(id: StringName) -> void:
	if not is_open():
		id = &""
	if id == _highlighted:
		return
	_highlighted = id
	_refresh(&"")


## A slot picked in the parts panel; shown like an aimed one until cleared.
func set_focus(id: StringName) -> void:
	if id == _focus:
		return
	_focus = id
	_refresh(&"")


## The item the player has selected: empty slots it fits turn green, the other
## empty slots grey. Items that fit no slot change nothing.
func set_held_item(item: ItemDefinition) -> void:
	var part: ItemDefinition = null
	for slot: VehiclePartSlot in state.get_slots():
		if slot.item == item:
			part = item
	if part == _held:
		return
	_held = part
	_refresh(&"")


## How an empty slot shows right now.
func tint_of(id: StringName) -> Tint:
	if _held == null:
		return Tint.MISSING
	return Tint.FITS if state.get_slot(id).item == _held else Tint.OTHER


func play_starter(sound: StringName) -> void:
	var stream: AudioStreamWAV = VehiclePartsSounds.get_sound(sound)
	if stream == null or _starter == null:
		return
	_starter.stream = stream
	if _starter.is_inside_tree():
		_starter.play()


func last_starter_sound() -> AudioStream:
	return _starter.stream if _starter != null else null


func _physics_process(_delta: float) -> void:
	if is_open() != _open:
		_set_open(not _open)


func _process(_delta: float) -> void:
	# Empty slots pulse.
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	for tint in _fills.size():
		_fills[tint].albedo_color.a = lerpf(0.22, 0.5, pulse)
		_outlines[tint].albedo_color.a = lerpf(0.55, 1.0, pulse)


func _set_open(value: bool) -> void:
	_open = value
	set_process(value)
	for target: VehiclePartTarget in targets.values():
		target.collision_layer = TARGET_LAYER if value else 0
	if is_instance_valid(engine_target):
		engine_target.collision_layer = TARGET_LAYER if value else 0
	if not value:
		_highlighted = &""
		_focus = &""
	_refresh(&"")


func _refresh(_id: StringName) -> void:
	if is_instance_valid(engine_target):
		engine_target.refresh(_open and _highlighted == VehicleEngineTarget.SLOT_ID)
	for id: StringName in _visuals:
		var fitted: bool = state.has_part(id)
		var marked: bool = _open and (id == _highlighted or id == _focus)
		var condition: float = state.get_condition(id)
		var tint: Tint = tint_of(id)
		for visual: GeometryInstance3D in _visuals[id]:
			if not is_instance_valid(visual):
				continue
			if visual is Sprite3D:
				var sprite := visual as Sprite3D
				sprite.visible = _open
				var color := Color.WHITE
				if not fitted:
					color = TINT_COLORS[tint]
				elif condition < BAD_CONDITION:
					color = BAD_COLOR.lightened(0.2)
				elif condition < WORN_CONDITION:
					color = WORN_COLOR.lightened(0.2)
				color.a = 1.0
				sprite.modulate = color.lightened(0.35) if marked else color
				continue
			if fitted or not _open:
				visual.visible = fitted
				visual.material_override = _original_overrides.get(visual)
				var overlay: Material = null
				if _open:
					if marked:
						overlay = _glow
					elif condition < BAD_CONDITION:
						overlay = _bad
					elif condition < WORN_CONDITION:
						overlay = _worn
				visual.material_overlay = overlay
			else:
				# Empty slot: a pulsing ghost seen through other parts.
				visual.visible = true
				visual.material_override = _fills[tint]
				visual.material_overlay = _glow if marked else _outlines[tint]
		var label: Label3D = labels[id]
		label.visible = _open and not fitted
		label.modulate = TINT_COLORS[tint].lightened(0.3)
		var icon := label.get_child(0) as Sprite3D
		if icon != null:
			icon.modulate = label.modulate


func _make_materials() -> void:
	_glow = _flat(Color(1.0, 0.85, 0.45, 0.45), true)
	_glow.render_priority = 3
	for color: Color in TINT_COLORS:
		var fill := _flat(Color(color, 0.35), true)
		fill.render_priority = 2
		_fills.append(fill)
		var outline := _flat(Color(color.darkened(0.1), 0.9), true)
		outline.grow = true
		outline.grow_amount = 0.006
		outline.cull_mode = BaseMaterial3D.CULL_FRONT
		outline.render_priority = 1
		_outlines.append(outline)
	_worn = _flat(WORN_COLOR, false)
	_bad = _flat(BAD_COLOR, false)


static func _flat(color: Color, through: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.no_depth_test = through
	return material


## "Spark Plug 2 – MISSING" with the part's icon, floating over the slot and
## turned to the camera.
func _make_label(slot: VehiclePartSlot, bounds: AABB, index: int) -> Label3D:
	var label := Label3D.new()
	label.name = "Missing_%s" % slot.id
	label.text = "%s – MISSING" % slot.get_display_name()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 32
	label.outline_size = 10
	label.outline_modulate = Color(0.06, 0.05, 0.04, 0.9)
	label.render_priority = 4
	label.outline_render_priority = 3
	var lift: float = 0.08 + (0.05 * (slot.unit % 2) if slot.unit > 0 else 0.0)
	if uses_engine_model:
		label.position = Vector3(bounds.get_center().x, bounds.end.y + lift, bounds.get_center().z)
	else:
		label.position = bounds.get_center() + Vector3(0, -0.2, 0)
	label.visible = false
	add_child(label)
	_slot_nodes.append(label)
	var icon := Sprite3D.new()
	icon.texture = slot.item.icon if slot.item != null else null
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.no_depth_test = true
	icon.fixed_size = true
	icon.pixel_size = 0.00032
	icon.render_priority = 4
	icon.position = Vector3(0, 0.03, 0)
	icon.visible = uses_engine_model
	label.add_child(icon)
	return label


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
	_slot_nodes.append(target)
	return target


## One target over the whole engine (or the empty bay): pull or fit an engine.
func _make_engine_target(area: AABB) -> VehicleEngineTarget:
	var target := VehicleEngineTarget.new()
	target.name = "EngineTarget"
	target.rig = self
	target.collision_layer = 0
	target.collision_mask = 0
	target.monitoring = false
	target.position = area.get_center()
	var shape := BoxShape3D.new()
	shape.size = area.size.max(Vector3.ONE * MIN_TARGET_SIZE)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	target.add_child(collider)
	add_child(target)
	target.build_outline(shape.size, _fills[Tint.MISSING], _outlines[Tint.MISSING], _glow)
	_slot_nodes.append(target)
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
	_slot_nodes.append(node)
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
	_slot_nodes.append(sprite)
	return sprite


## Without an engine model: a grid over the front of the car.
func _grid_spot(index: int, count: int, body: AABB) -> Vector3:
	var columns: int = maxi(1, ceili(sqrt(float(count))))
	var column: int = index % columns
	var row: int = index / columns
	return Vector3(body.get_center().x + (column - (columns - 1) * 0.5) * 0.4,
		body.position.y + body.size.y * 0.62,
		body.position.z + 0.55 + row * 0.42)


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
	var mount: VehicleEngineMount = VehiclePartsService.mount_of(vehicle)
	var model: Node3D = mount.get_model() if mount != null else null
	if model == null:
		return meshes
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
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
