class_name VehiclePartTarget
extends Area3D
## The aimable spot of one engine part slot. VehicleInteraction offers it as a
## hold-F action; everything it does goes through VehiclePartsService. With the
## hood (or service point) closed it offers nothing, so F keeps its usual use.

var rig: VehiclePartsRig
var slot_id: StringName


func get_interaction_prompt(interaction: VehicleInteraction) -> String:
	if not rig.is_open():
		return ""
	return rig.service.describe(interaction, rig.state, slot_id)


func get_hold_problem(interaction: VehicleInteraction) -> String:
	return rig.service.hold_problem(interaction, rig.state, slot_id)


func get_hold_seconds(_interaction: VehicleInteraction) -> float:
	return rig.service.remove_seconds if rig.state.has_part(slot_id) else rig.service.install_seconds


func finish_hold(interaction: VehicleInteraction) -> String:
	return rig.service.work_on(interaction, rig.state, slot_id)


func set_aimed(aimed: bool) -> void:
	rig.highlight(slot_id if aimed and rig.is_open() else &"")
