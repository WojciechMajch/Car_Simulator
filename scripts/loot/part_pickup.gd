class_name PartPickup
extends ItemPickup
## An engine part lying around, with its condition. Placed by LootService.

## Item state handed to the inventory, e.g. {"condition": 42.0}.
var state: Dictionary = {}


## Real-scale parts are tiny; each shows at least this big so it can be found.
const MIN_SIZE: float = 0.32


func _ready() -> void:
	collision_layer = QUERY_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = false
	var bounds := AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.3, 0.4))
	var path: String = String(item.get_meta(&"model", "")) if item != null else ""
	if ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		add_child(model)
		var box: AABB = _model_bounds(model)
		var grow: float = clampf(MIN_SIZE / maxf(box.get_longest_axis_size(), 0.001), 1.0, 12.0)
		model.scale = Vector3.ONE * grow
		# Centre it and stand it on the ground, whatever the model's origin.
		model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * grow
		bounds = AABB(Vector3(-box.size.x, 0, -box.size.z) * grow * 0.5, box.size * grow)
		for mesh: Node in model.find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).visibility_range_end = 120.0
	var shape_box := BoxShape3D.new()
	shape_box.size = bounds.size.max(Vector3.ONE * 0.4)
	var shape := CollisionShape3D.new()
	shape.shape = shape_box
	shape.position = bounds.get_center()
	add_child(shape)


func _model_bounds(model: Node3D) -> AABB:
	var box := AABB()
	var to_model: Transform3D = model.global_transform.affine_inverse() if model.is_inside_tree() else Transform3D.IDENTITY
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var local: Transform3D = to_model * mesh.global_transform if model.is_inside_tree() else _relative(mesh, model)
		var part: AABB = local * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


func _relative(node: Node3D, top: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != null and node != top:
		out = node.transform * out
		node = node.get_parent() as Node3D
	return out


func collect(inventory: PlayerInventory) -> bool:
	if collected or inventory == null or item == null:
		return false
	if not inventory.try_add(item, 1, state):
		return false
	collected = true
	hide()
	queue_free()
	return true
