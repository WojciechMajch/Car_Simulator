class_name VehicleEngineTarget
extends Area3D
## The whole engine (or the empty engine bay) as an aimable hold-F target:
## pull the engine out, or put the held engine in. Like VehiclePartTarget it
## only offers something while the hood is open, and every change goes through
## VehiclePartsService. An empty bay shows as a pulsing ghost box.

## What the rig's highlight uses for the whole engine.
const SLOT_ID: StringName = &"__engine__"

var rig: VehiclePartsRig
var _box: MeshInstance3D
var _fill: Material
var _outline: Material


## A box over the target, shown as a ghost while the bay is empty and as an
## outline while aimed at.
func build_outline(size: Vector3, fill: Material, outline: Material, _glow: Material) -> void:
	_fill = fill
	_outline = outline
	var mesh := BoxMesh.new()
	mesh.size = size
	_box = MeshInstance3D.new()
	_box.name = "Outline"
	_box.mesh = mesh
	_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box.visible = false
	add_child(_box)


func refresh(aimed: bool) -> void:
	if _box == null:
		return
	var empty: bool = not rig.state.has_engine
	_box.visible = rig.is_open() and (empty or aimed)
	# An empty bay is a filled ghost; a fitted engine only gets an outline.
	_box.material_override = _fill if empty else _outline
	_box.material_overlay = _outline if empty and aimed else null


## Parts inside the engine take priority when aimed at (VehicleInteraction).
func is_fallback_target() -> bool:
	return true


func get_interaction_prompt(interaction: VehicleInteraction) -> String:
	if not rig.is_open():
		return ""
	return rig.service.describe_engine(interaction, rig.state.vehicle())


func get_hold_problem(interaction: VehicleInteraction) -> String:
	return rig.service.engine_hold_problem(interaction, rig.state.vehicle())


func get_hold_seconds(_interaction: VehicleInteraction) -> float:
	return rig.service.engine_swap_seconds


func finish_hold(interaction: VehicleInteraction) -> String:
	return rig.service.work_on_engine(interaction, rig.state.vehicle())


func set_aimed(aimed: bool) -> void:
	rig.highlight(SLOT_ID if aimed and rig.is_open() else &"")
