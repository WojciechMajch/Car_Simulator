class_name RevolverDefinition
extends ItemDefinition

const CAPACITY: int = 6
var capacity: int:
	get:
		return CAPACITY

@export var damage: float = 34.0
@export var firing_delay: float = 0.32
@export_range(0.5, 6.0, 0.05) var reload_duration: float = 1.95
@export var range_m: float = 110.0
@export_flags_3d_physics var hit_mask: int = 1
@export var hip_spread_degrees: float = 2.0
@export var aimed_spread_degrees: float = 0.22


func create_state() -> Dictionary:
	return {"rounds": capacity, "chamber": 0}


func equip(
	state: Dictionary, model: Node3D, camera: PlayerCamera, audio: AudioStreamPlayer
) -> EquippedItem:
	var revolver_view := model as RevolverView
	if revolver_view == null:
		push_warning("Revolver view scene requires a RevolverView root.")
		return super.equip(state, model, camera, audio)
	var behavior := RevolverController.new()
	behavior.configure(self, state, revolver_view, camera, audio)
	return behavior
