class_name EquippedJerryCan
extends EquippedItem

var capacity: float
var state: Dictionary
var view: JerryCanView


func configure(liters: float, slot_state: Dictionary, model: Node3D) -> void:
	capacity = liters
	state = slot_state
	view = model as JerryCanView
	_refresh_view()


func fuel_liters() -> float:
	return clampf(float(state.get("fuel_liters", 0.0)), 0.0, capacity)


func has_room() -> bool:
	return fuel_liters() < capacity


func transfer_fuel(target: Node, amount: float) -> float:
	var current: float = fuel_liters()
	var moved: float
	if target is FuelCache:
		moved = (target as FuelCache).take_fuel(minf(capacity - current, amount))
		state["fuel_liters"] = current + moved
	elif target is VehicleFuel:
		moved = (target as VehicleFuel).accept_fuel(minf(current, amount))
		state["fuel_liters"] = current - moved
	if moved > 0.0:
		_refresh_view()
	return moved


func status_text() -> String:
	return "%.1f / %.1f L" % [fuel_liters(), capacity]


func _refresh_view() -> void:
	if is_instance_valid(view):
		view.set_fuel_liters(fuel_liters(), capacity)


func draw_liters(requested: float) -> float:
	var moved := clampf(requested, 0, fuel_liters())
	if moved > 0:
		state["fuel_liters"] = fuel_liters() - moved
		_refresh_view()
	return moved
