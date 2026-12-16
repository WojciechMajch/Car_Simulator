class_name JunkyardCounter
extends Node3D
## The junkyard office counter: F opens the trading panel.

@export var junkyard: Junkyard
@export_range(0.5, 8.0, 0.1, "suffix:m") var interaction_range: float = 3.0


func _ready() -> void:
	add_to_group(VehicleInteraction.INTERACTABLE_GROUP)
	if junkyard == null:
		junkyard = get_parent() as Junkyard


func get_interaction_range() -> float:
	return interaction_range


func get_interaction_prompt(_interaction: VehicleInteraction) -> String:
	return "Press F to trade at the junkyard" if junkyard != null else ""


func interact(interaction: VehicleInteraction) -> void:
	var equipment: PlayerEquipment = interaction.get_equipment()
	if equipment != null and junkyard != null:
		equipment.open_shop(junkyard, interaction)
