class_name VehiclePartsLayout
extends Resource
## The engine part slots of one or more vehicle models.

## Vehicle scenes this layout is for (res:// paths). Empty: the default layout.
@export var vehicle_scenes: PackedStringArray = []
@export var slots: Array[VehiclePartSlot] = []
## Cylinders when the vehicle has no engine model to count them on.
@export_range(1, 16) var default_cylinders: int = 4


func get_slot(id: StringName) -> VehiclePartSlot:
	for slot: VehiclePartSlot in slots:
		if slot.id == id:
			return slot
	return null


func is_for(scene_path: String) -> bool:
	return vehicle_scenes.has(scene_path)
