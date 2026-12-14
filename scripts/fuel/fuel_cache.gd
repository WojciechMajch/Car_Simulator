class_name FuelCache
extends Node3D
## A rusted field tank that can transfer its remaining fuel into a Jerry Can.

const GROUP: StringName = &"fuel_caches"
const CAPACITY_LITERS: float = 250.0

@export var fuel_liters: float = 7.5
var fill_label: Label3D


func _ready() -> void:
	add_to_group(GROUP)
	if fill_label == null:
		fill_label = get_node_or_null(^"FillLabel") as Label3D
	_update_label()


func take_fuel(amount_liters: float) -> float:
	var taken: float = minf(maxf(amount_liters, 0.0), fuel_liters)
	fuel_liters -= taken
	_update_label()
	return taken


func set_fill_label(label: Label3D) -> void:
	fill_label = label
	_update_label()


func _update_label() -> void:
	if fill_label == null:
		return
	var percent: int = roundi(fuel_liters / CAPACITY_LITERS * 100.0)
	fill_label.text = "Gas Tank - %d%% - %.1f L" % [percent, fuel_liters]
