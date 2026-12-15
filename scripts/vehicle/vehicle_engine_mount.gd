class_name VehicleEngineMount
extends Marker3D
## Mounts a standalone engine model and hides matching parts baked into the car.

const BOUNDS_MATCH_TOLERANCE: float = 0.02

@export var engine_model: PackedScene
@export var engine_model_transform: Transform3D = Transform3D.IDENTITY
@export var cast_engine_shadows: bool = true


func _ready() -> void:
	if engine_model == null:
		push_error("VehicleEngineMount requires an engine model scene.")
		return
	var vehicle_model: Node = get_parent()
	var engine_instance: Node3D = engine_model.instantiate() as Node3D
	if engine_instance == null:
		push_error("VehicleEngineMount engine model root must be a Node3D.")
		return
	engine_instance.transform = engine_model_transform
	add_child(engine_instance)
	for engine_part: Node in engine_instance.get_children():
		var mounted_mesh: MeshInstance3D = engine_part as MeshInstance3D
		if mounted_mesh != null and not cast_engine_shadows:
			mounted_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var baked_mesh: MeshInstance3D = vehicle_model.get_node_or_null(
			NodePath(String(engine_part.name))
		) as MeshInstance3D
		if mounted_mesh != null and baked_mesh != null and _bounds_match(baked_mesh, mounted_mesh):
			baked_mesh.hide()


func _bounds_match(first: MeshInstance3D, second: MeshInstance3D) -> bool:
	var first_bounds: AABB = first.global_transform * first.get_aabb()
	var second_bounds: AABB = second.global_transform * second.get_aabb()
	return (
		first_bounds.position.distance_to(second_bounds.position) <= BOUNDS_MATCH_TOLERANCE
		and first_bounds.size.distance_to(second_bounds.size) <= BOUNDS_MATCH_TOLERANCE
	)
