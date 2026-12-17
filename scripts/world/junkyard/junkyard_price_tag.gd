class_name JunkyardPriceTag
extends Node3D
## Added to a car on display: a floating price sign, and the F action that buys
## the car. Removed when the car is bought.

const RANGE: float = 3.6

var junkyard: Junkyard
var _label: Label3D


func _ready() -> void:
	add_to_group(VehicleInteraction.INTERACTABLE_GROUP)
	var vehicle := get_parent() as Node3D
	var seat := _seat()
	# Stand at the driver's door, where the player would try to get in.
	position = seat.position if seat != null else Vector3(0.0, 1.0, 0.0)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = false
	_label.font_size = 64
	_label.pixel_size = 0.006
	_label.outline_size = 14
	_label.modulate = Color("#f1d9a6")
	_label.outline_modulate = Color(0.08, 0.06, 0.05)
	_label.position = Vector3(-position.x, 1.6, -position.z)
	_label.visibility_range_end = 60.0
	add_child(_label)
	_refresh_label()
	# The parts state is attached right after the car enters the tree.
	_watch_parts.call_deferred()


func _watch_parts() -> void:
	var parts: VehiclePartsState = VehiclePartsState.of(get_parent())
	if parts != null and not parts.changed.is_connected(_on_parts_changed):
		parts.changed.connect(_on_parts_changed)
	_refresh_label()


func _on_parts_changed(_slot_id: StringName) -> void:
	_refresh_label()


## Name, price and the state of the engine parts: "Condition 63% · Battery missing".
func _refresh_label() -> void:
	var vehicle := get_parent() as Node3D
	var text: String = "%s\n%s" % [_vehicle_name(vehicle), PlayerWallet.format(_price())]
	var parts: VehiclePartsState = VehiclePartsState.of(vehicle)
	if parts != null:
		text += "\n" + parts.summary()
	_label.text = text


func get_label_text() -> String:
	return _label.text if _label != null else ""


func get_interaction_range() -> float:
	return RANGE


func get_interaction_prompt(_interaction: VehicleInteraction) -> String:
	if junkyard == null:
		return ""
	# The name is on the floating sign; the prompt label is narrow.
	return "Press F to buy for %s" % PlayerWallet.format(_price())


func interact(interaction: VehicleInteraction) -> void:
	var equipment: PlayerEquipment = interaction.get_equipment()
	if junkyard == null or equipment == null:
		return
	var vehicle := get_parent() as Node3D
	var problem: String = junkyard.buy_vehicle(equipment.wallet, interaction.get_peer_id(), vehicle)
	if problem.is_empty():
		interaction.show_message("Bought %s - it is waiting in the red zone" % _vehicle_name(vehicle))
	else:
		interaction.show_message(problem)


func _price() -> int:
	return junkyard.vehicle_price(get_parent() as Node3D) if junkyard != null else 0


func _seat() -> DriverSeat:
	for child: Node in get_parent().get_children():
		if child is DriverSeat:
			return child
	return null


static func _vehicle_name(vehicle: Node) -> String:
	var stats := vehicle.get("stats") as VehicleStats if vehicle != null else null
	return stats.vehicle_name if stats != null else String(vehicle.name)
