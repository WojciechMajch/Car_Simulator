class_name VehicleEngineFit
extends Resource
## Which engine types fit one vehicle, and where each sits: the engine model's
## transform under the vehicle's EngineMount, per type. A type without an entry
## does not fit. Made by tools/fit_engine_bays.gd from the EngineBay box.

@export var mounts: Dictionary[StringName, Transform3D] = {}


func allows(engine_type: StringName) -> bool:
	return mounts.has(engine_type)


func mount_for(engine_type: StringName) -> Transform3D:
	return mounts.get(engine_type, Transform3D.IDENTITY)


## "I4, I6" for a message.
func describe() -> String:
	var names: PackedStringArray = []
	for type: StringName in mounts:
		names.append(String(type).to_upper())
	return ", ".join(names)
