class_name VehicleEngineMount
extends Marker3D
## Mounts a standalone engine model and hides matching parts baked into the car.

@export var engine_model: PackedScene


func _ready() -> void:
	if engine_model == null:
		push_error("VehicleEngineMount requires an engine model scene.")
		return
	var vehicle_model: Node = get_parent()
	var engine_instance: Node3D = engine_model.instantiate() as Node3D
	if engine_instance == null:
		push_error("VehicleEngineMount engine model root must be a Node3D.")
		return
	for engine_part: Node in engine_instance.get_children():
		var baked_part: Node3D = vehicle_model.get_node_or_null(NodePath(String(engine_part.name))) as Node3D
		if baked_part != null:
			baked_part.hide()
	add_child(engine_instance)
