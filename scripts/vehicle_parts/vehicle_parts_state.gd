class_name VehiclePartsState
extends Node
## The engine parts of one vehicle: which are fitted and their condition
## (0-100 %). A missing part has no entry. Lives as "PartsState" under the
## vehicle and is the drivetrain's `modifiers` hook (can_start, power and fuel
## factors). Changed only through VehiclePartsService.

signal changed(slot_id: StringName)

const NODE_NAME: StringName = &"PartsState"

var layout: VehiclePartsLayout
## Seed for this vehicle's random effects, so they replay the same everywhere.
var parts_seed: int = 0
var _conditions: Dictionary = {}


static func of(vehicle: Node) -> VehiclePartsState:
	return vehicle.get_node_or_null(NodePath(String(NODE_NAME))) as VehiclePartsState if vehicle != null else null


## Starts with every slot fitted at full condition.
func setup(value: VehiclePartsLayout, seed_value: int) -> void:
	layout = value
	parts_seed = seed_value
	_conditions.clear()
	for slot: VehiclePartSlot in layout.slots:
		_conditions[slot.id] = 100.0


func get_slots() -> Array[VehiclePartSlot]:
	return layout.slots if layout != null else ([] as Array[VehiclePartSlot])


func get_slot(id: StringName) -> VehiclePartSlot:
	return layout.get_slot(id) if layout != null else null


func has_part(id: StringName) -> bool:
	return _conditions.has(id)


## Condition in %, or -1 when the part is missing.
func get_condition(id: StringName) -> float:
	return float(_conditions.get(id, -1.0))


func set_condition(id: StringName, condition: float) -> void:
	if get_slot(id) == null:
		return
	_conditions[id] = clampf(condition, 0.0, 100.0)
	changed.emit(id)


## Takes the part out; returns its condition (-1 if there was none).
func take_part(id: StringName) -> float:
	var condition: float = get_condition(id)
	if _conditions.erase(id):
		changed.emit(id)
	return condition


func vehicle() -> Node3D:
	return get_parent() as Node3D


# --- Drivetrain modifiers ----------------------------------------------------

func can_start() -> bool:
	return true


func get_power_factor() -> float:
	return 1.0


func get_fuel_factor() -> float:
	return 1.0
