class_name WreckSearchTarget
extends Area3D
## The aimable box around an abandoned wreck. VehicleInteraction offers it as a
## hold-F search; LootService decides what it gives.

const NODE_NAME: StringName = &"SearchTarget"

var service: LootService
var wreck: Node3D


func get_interaction_prompt(_interaction: VehicleInteraction) -> String:
	return "Wreck · Already searched" if service.is_searched(wreck) else "Hold F to search wreck"


func get_hold_problem(_interaction: VehicleInteraction) -> String:
	return "Already searched" if service.is_searched(wreck) else ""


func get_hold_seconds(_interaction: VehicleInteraction) -> float:
	return service.search_seconds


func finish_hold(interaction: VehicleInteraction) -> String:
	var equipment: PlayerEquipment = interaction.get_equipment()
	return service.search(interaction.get_peer_id(), equipment.inventory if equipment != null else null, wreck)
