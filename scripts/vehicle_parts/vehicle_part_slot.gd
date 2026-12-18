class_name VehiclePartSlot
extends Resource
## One engine part position on a vehicle: which item fits, and which meshes of
## the engine model show it. A `per_cylinder` slot (spark plugs) becomes one
## slot per cylinder on the vehicle: "spark_plugs_1", "spark_plugs_2", ...

@export var id: StringName
@export var item: ItemDefinition
## Engine model mesh names that show this part (matched case-insensitively,
## `*` wildcards). No match: the part gets a generated box as a fallback.
## The engine models name their battery "Cube.001" (Godot: "Cube_001").
@export var mesh_patterns: PackedStringArray = []
## Size of the generated box when no mesh matches, in m.
@export var box_size: Vector3 = Vector3(0.3, 0.22, 0.2)
## One part per cylinder (each its own slot, the n-th matching mesh).
@export var per_cylinder: bool = false

## For a per-cylinder unit: its number (1-based) and the layout slot it comes from.
var unit: int = 0
var group: StringName


func get_display_name() -> String:
	var base: String = item.item_name if item != null else String(group if unit > 0 else id).capitalize()
	return "%s %d" % [base, unit] if unit > 0 else base


## The layout slot's id (the same as `id` unless this is a per-cylinder unit).
func get_group() -> StringName:
	return group if unit > 0 else id


func matches(mesh_name: String) -> bool:
	for pattern: String in mesh_patterns:
		if mesh_name.matchn(pattern):
			return true
	return false


## The slots this layout slot makes on a vehicle with `cylinders` cylinders.
func expand(cylinders: int) -> Array[VehiclePartSlot]:
	var out: Array[VehiclePartSlot] = []
	if not per_cylinder:
		out.append(self)
		return out
	for number in range(1, maxi(cylinders, 1) + 1):
		var copy := duplicate() as VehiclePartSlot
		copy.per_cylinder = false
		copy.unit = number
		copy.group = id
		copy.id = StringName("%s_%d" % [id, number])
		out.append(copy)
	return out
