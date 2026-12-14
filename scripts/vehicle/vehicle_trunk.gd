class_name VehicleTrunk
extends Marker3D
## Persistent item storage and interaction point at a vehicle's rear.

const GROUP: StringName = &"vehicle_trunks"

var inventory: PlayerInventory
var is_open: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	var vehicle: Node = get_parent()
	var stats: VehicleStats = vehicle.get("stats") as VehicleStats
	var capacity: int = stats.trunk_slots if stats != null else 6
	inventory = PlayerInventory.new(capacity)


func get_vehicle_name() -> String:
	var vehicle: Node = get_parent()
	var stats: VehicleStats = vehicle.get("stats") as VehicleStats
	return stats.vehicle_name if stats != null else vehicle.name
