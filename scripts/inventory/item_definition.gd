class_name ItemDefinition
extends Resource

@export var item_name: String
@export var icon: Texture2D
@export var view_scene: PackedScene


func create_state() -> Dictionary:
	return {}


func equip(
	_state: Dictionary, _model: Node3D, _camera: PlayerCamera, _audio: AudioStreamPlayer
) -> EquippedItem:
	return EquippedItem.new()
