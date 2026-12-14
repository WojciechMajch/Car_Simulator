class_name JerryCanDefinition
extends ItemDefinition

@export_range(1.0, 100.0, 0.5, "suffix:L") var capacity_liters: float = 20.0


func create_state() -> Dictionary:
	return {"fuel_liters": 0.0}


func equip(
	state: Dictionary, model: Node3D, _camera: PlayerCamera, _audio: AudioStreamPlayer
) -> EquippedItem:
	var behavior := EquippedJerryCan.new()
	behavior.configure(capacity_liters, state, model)
	return behavior
