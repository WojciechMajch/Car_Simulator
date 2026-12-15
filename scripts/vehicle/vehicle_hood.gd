class_name VehicleHood
extends Marker3D
## Interaction point for a vehicle's hinged hood.

const GROUP: StringName = &"vehicle_hoods"

@export var hood_mesh: Node3D
@export_range(0.5, 6.0, 0.1) var open_angle_degrees: float = 65.0
@export_range(0.05, 2.0, 0.05) var animation_seconds: float = 0.45

var is_open: bool = false
var _closed_rotation: Vector3
var _hinge_pivot: Node3D
var _transition: Tween


func _ready() -> void:
	if hood_mesh == null:
		var vehicle_model: Node = get_parent().get_node_or_null(^"car_model")
		if vehicle_model != null:
			hood_mesh = vehicle_model.find_child("Hood", true, false) as Node3D
	if hood_mesh == null:
		push_error("VehicleHood could not find a Node3D named Hood under car_model.")
		return
	var mesh_instance: MeshInstance3D = hood_mesh as MeshInstance3D
	if mesh_instance == null:
		push_error("VehicleHood requires its Hood node to be a MeshInstance3D.")
		return
	var hood_parent: Node = hood_mesh.get_parent()
	var original_transform: Transform3D = hood_mesh.transform
	var hood_bounds: AABB = mesh_instance.get_aabb()
	var hinge_point: Vector3 = Vector3(hood_bounds.position.x, hood_bounds.position.y, 0.0)
	_hinge_pivot = Node3D.new()
	_hinge_pivot.name = "HoodHingePivot"
	hood_parent.add_child(_hinge_pivot)
	_hinge_pivot.transform = original_transform
	_hinge_pivot.position = original_transform * hinge_point
	hood_mesh.reparent(_hinge_pivot, true)
	_closed_rotation = _hinge_pivot.rotation
	add_to_group(GROUP)


func toggle() -> void:
	if not is_instance_valid(hood_mesh) or not is_instance_valid(_hinge_pivot):
		return
	is_open = not is_open
	if _transition != null and _transition.is_running():
		_transition.kill()
	var target_rotation: Vector3 = _closed_rotation
	if is_open:
		target_rotation.z += deg_to_rad(open_angle_degrees)
	_transition = create_tween()
	_transition.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(_hinge_pivot, "rotation", target_rotation, animation_seconds)
