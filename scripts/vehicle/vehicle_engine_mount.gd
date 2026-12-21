class_name VehicleEngineMount
extends Marker3D
## Mounts a standalone engine model and hides matching parts baked into the car.
## The engine can be swapped at runtime (VehiclePartsService): `fit` says which
## engine types go in and where each sits, `engine_item` is the engine fitted.

const BOUNDS_MATCH_TOLERANCE: float = 0.02
const MODEL_NAME: StringName = &"EngineModel"

signal engine_changed

@export var engine_model: PackedScene
@export var engine_model_transform: Transform3D = Transform3D.IDENTITY
@export var cast_engine_shadows: bool = true
## The engine fitted when the vehicle spawns (its type picks the transform in `fit`).
@export var engine_item: EngineDefinition
## Engine types that fit this vehicle and their transforms.
@export var fit: VehicleEngineFit

var _model: Node3D


func _ready() -> void:
	if engine_model == null:
		push_error("VehicleEngineMount requires an engine model scene.")
		return
	if engine_item != null and fit != null and fit.allows(engine_item.engine_type):
		engine_model_transform = fit.mount_for(engine_item.engine_type)
	_show_model()
	var vehicle_model: Node = get_parent()
	for engine_part: Node in _model.get_children():
		var mounted_mesh: MeshInstance3D = engine_part as MeshInstance3D
		var baked_mesh: MeshInstance3D = vehicle_model.get_node_or_null(
			NodePath(String(engine_part.name))
		) as MeshInstance3D
		if mounted_mesh != null and baked_mesh != null and _bounds_match(baked_mesh, mounted_mesh):
			baked_mesh.hide()


func has_engine() -> bool:
	return is_instance_valid(_model)


## The fitted engine's model, or null.
func get_model() -> Node3D:
	return _model if is_instance_valid(_model) else null


## Takes the engine model out (the item is handed out by VehiclePartsService).
func remove_engine() -> void:
	if is_instance_valid(_model):
		remove_child(_model)
		_model.queue_free()
	_model = null
	engine_changed.emit()


## Puts `item`'s model in, at the transform `fit` gives its type.
func install_engine(item: EngineDefinition) -> void:
	if is_instance_valid(_model):
		remove_engine()
	engine_item = item
	engine_model = item.engine_model
	if fit != null and fit.allows(item.engine_type):
		engine_model_transform = fit.mount_for(item.engine_type)
	_show_model()
	engine_changed.emit()


func _show_model() -> void:
	_model = engine_model.instantiate() as Node3D
	if _model == null:
		push_error("VehicleEngineMount engine model root must be a Node3D.")
		return
	_model.name = MODEL_NAME
	_model.transform = engine_model_transform
	add_child(_model)
	if not cast_engine_shadows:
		for mesh: Node in _model.find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bounds_match(first: MeshInstance3D, second: MeshInstance3D) -> bool:
	var first_bounds: AABB = first.global_transform * first.get_aabb()
	var second_bounds: AABB = second.global_transform * second.get_aabb()
	return (
		first_bounds.position.distance_to(second_bounds.position) <= BOUNDS_MATCH_TOLERANCE
		and first_bounds.size.distance_to(second_bounds.size) <= BOUNDS_MATCH_TOLERANCE
	)
