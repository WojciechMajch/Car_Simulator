class_name VehiclePartSlot
extends Resource
## One engine part position on a vehicle: which item fits, and which meshes of
## the engine model show it.

@export var id: StringName
@export var item: ItemDefinition
## Engine model mesh names that show this part (matched case-insensitively,
## `*` wildcards). Empty: the part gets a generated box (e.g. the battery).
@export var mesh_patterns: PackedStringArray = []
## Size of the generated box when no mesh matches, in m.
@export var box_size: Vector3 = Vector3(0.3, 0.22, 0.2)


func get_display_name() -> String:
	return item.item_name if item != null else String(id).capitalize()


func matches(mesh_name: String) -> bool:
	for pattern: String in mesh_patterns:
		if mesh_name.matchn(pattern):
			return true
	return false
