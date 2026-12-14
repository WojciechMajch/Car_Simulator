class_name JerryCanView
extends Node3D

var fill_label: Label3D


func _ready() -> void:
	fill_label = get_node_or_null("FillLabel") as Label3D
	if fill_label == null:
		push_error("JerryCanView: FillLabel child is missing on %s." % get_path())


func set_fuel_liters(fuel_liters: float, capacity_liters: float) -> void:
	if not is_instance_valid(fill_label):
		return
	var percent: int = roundi(fuel_liters / capacity_liters * 100.0)
	fill_label.text = "Jerry Can - %d%% - %.1f L" % [percent, fuel_liters]
