class_name VehicleInteraction
extends Node
## Walks the player in and out of any vehicle that carries a DriverSeat.
##
## While on foot the nearest free seat within `interaction_range` is offered on
## the prompt; F enters it, F again leaves it. Exiting is refused above
## `max_exit_speed_kmh`. The engine is never touched here, so a car left running
## keeps idling while the player walks away, and a car left off stays off.
##
## This is the only node that knows about both the player and a vehicle: it calls
## down into them (set_active, set_occupied, teleport_to) and owns the camera
## hand-over, so neither the player nor the car holds a reference to the other.
##
## It never stores a car. A vehicle is whatever seat it was last offered or is
## currently sitting in, and the vehicle's camera is asked for through that seat,
## so the same code drives any number of vehicles. The entered and exited signals
## carry the specific seat, which is the pairing a multiplayer layer has to
## replicate.

## Emitted when the free seat offered to the player changes.
signal seat_offered(seat: DriverSeat)
signal seat_unoffered(seat: DriverSeat)
## Emitted with the seat the player took or left, once per transition.
signal vehicle_entered(seat: DriverSeat)
signal vehicle_exited(seat: DriverSeat)

const RECOVERY_HOLD_SECONDS: float = 2.0
const RECOVERY_PROMPT: String = "Hold F to flip vehicle"
const FUEL_TRANSFER_RATE_LITERS_PER_SECOND: float = 2.5

@export_group("Text")
## Shown while a free vehicle is in range.
@export var enter_prompt: String = "Press F to enter vehicle"
## Shown when an exit is refused because the car is still rolling.
@export var moving_message: String = "Vehicle must be stationary"

@export_group("Interaction")
## How close the player must stand to a seat to be offered it, in m.
@export var interaction_range: float = 3.5
## Maximum distance from a car's rear marker for trunk interaction, in m.
@export var trunk_range: float = 3.5
## Maximum distance from a fuel cache or vehicle fuel point, in m.
@export var fuel_range: float = 3.25
## The highest road speed an exit is allowed at, in km/h.
@export var max_exit_speed_kmh: float = 2.0
## How long a refusal message stays up, in s.
@export var message_duration: float = 2.0
## How far above the door position the ground probe starts, in m.
@export var ground_probe_height: float = 3.0
## How far above the ground the player is placed, in m.
@export var ground_clearance: float = 0.15

@export_group("References")
@export var player: PlayerController
@export var walking_camera: PlayerCamera
@export var prompt_label: Label
@export var message_label: Label
@export var instruments: InstrumentCluster

## The seat the player is sitting in, or null while on foot.
var _occupied_seat: DriverSeat = null
## The free seat offered this frame, or null.
var _nearest_seat: DriverSeat = null
var _held_recovery_seat: DriverSeat
var _recovery_seconds: float = 0.0
var _recovery_progress: ProgressBar
var _message_time_left: float = 0.0
var _nearest_trunk: VehicleTrunk
var _nearest_fuel_target: Node3D
var _fuel_target: Node3D
var _equipment: PlayerEquipment


func _ready() -> void:
	if not _has_references():
		set_physics_process(false)
		set_process_unhandled_input(false)
		return

	_recovery_progress = ProgressBar.new()
	_recovery_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recovery_progress.show_percentage = false
	_recovery_progress.max_value = RECOVERY_HOLD_SECONDS
	_recovery_progress.set_anchor_and_offset(SIDE_LEFT, 0.5, -88.0)
	_recovery_progress.set_anchor_and_offset(SIDE_RIGHT, 0.5, 88.0)
	_recovery_progress.set_anchor_and_offset(SIDE_TOP, 1.0, 4.0)
	_recovery_progress.set_anchor_and_offset(SIDE_BOTTOM, 1.0, 11.0)
	prompt_label.add_child(_recovery_progress)
	_recovery_progress.hide()
	_equipment = walking_camera.get_node_or_null("Equipment") as PlayerEquipment
	_show_message("")
	_set_on_foot()


func _physics_process(delta: float) -> void:
	_tick_message(delta)
	_update_offered_seat()
	_nearest_trunk = _find_nearest_trunk()
	_nearest_fuel_target = _find_nearest_fuel_target()
	_tick_fueling(delta)
	_update_recovery(delta)


## Offers the nearest free vehicle and announces the change. Only the seat is
## kept, so nothing here remembers a particular car between offers.
func _update_offered_seat() -> void:
	var previous: DriverSeat = _nearest_seat

	_nearest_seat = null
	if _occupied_seat == null:
		_nearest_seat = _find_nearest_free_seat()

	if prompt_label != null:
		var recovery: bool = _nearest_seat != null and _nearest_seat.can_recover()
		if _equipment != null and _equipment.is_trunk_open():
			prompt_label.visible = false
		elif _fuel_target != null:
			prompt_label.text = (
				"Hold E to fill Jerry Can" if _fuel_target is FuelCache else "Hold E to refuel car"
			)
			prompt_label.visible = true
		elif _nearest_fuel_target != null and _equipment != null and _equipment.has_selected_jerry_can():
			prompt_label.text = (
				"Hold E to fill Jerry Can"
				if _nearest_fuel_target is FuelCache else "Hold E to refuel car"
			)
			prompt_label.visible = true
		elif _nearest_trunk != null and _occupied_seat == null:
			prompt_label.text = "Press E to open trunk"
			prompt_label.visible = true
		else:
			prompt_label.text = RECOVERY_PROMPT if recovery else enter_prompt
			prompt_label.visible = _nearest_seat != null and (recovery or not _nearest_seat.needs_recovery())

	if _nearest_seat == previous:
		return

	if previous != null:
		seat_unoffered.emit(previous)
	if _nearest_seat != null:
		seat_offered.emit(_nearest_seat)


func _update_recovery(delta: float) -> void:
	if not is_instance_valid(_held_recovery_seat):
		_cancel_recovery()
		return
	if (
		_occupied_seat != null or _nearest_seat != _held_recovery_seat
		or not Input.is_action_pressed("interact") or not _held_recovery_seat.can_recover()
	):
		_cancel_recovery()
		return

	_recovery_seconds += delta
	_recovery_progress.value = _recovery_seconds
	if _recovery_seconds + 0.000001 >= RECOVERY_HOLD_SECONDS:
		if not _held_recovery_seat.recover():
			_show_message("No clear space to flip the vehicle here")
		_cancel_recovery()


func _cancel_recovery() -> void:
	_held_recovery_seat = null
	_recovery_seconds = 0.0
	_recovery_progress.value = 0.0
	_recovery_progress.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released("trunk_interact"):
		_fuel_target = null
		return
	if event.is_action_pressed("trunk_interact"):
		get_viewport().set_input_as_handled()
		if _equipment != null and _equipment.is_trunk_open():
			_equipment.close_trunk()
			return
		_nearest_fuel_target = _find_nearest_fuel_target()
		if _nearest_fuel_target != null and _equipment != null and _equipment.has_selected_jerry_can():
			_fuel_target = _nearest_fuel_target
			return
		_nearest_trunk = _find_nearest_trunk()
		if _occupied_seat == null and _nearest_trunk != null and _equipment != null:
			_equipment.open_trunk(_nearest_trunk)
		return
	if event.is_action_released("interact"):
		_cancel_recovery()
	if not event.is_action_pressed("interact"):
		return

	get_viewport().set_input_as_handled()

	if _occupied_seat != null:
		_try_exit()
		return

	# Resolve range at the input edge as well as on the physics tick.
	_update_offered_seat()
	if _nearest_seat == null:
		return
	if _nearest_seat.can_recover():
		_held_recovery_seat = _nearest_seat
		_recovery_progress.show()
	elif not _nearest_seat.needs_recovery():
		_enter(_nearest_seat)


## The closest free seat the player can reach, or null. Seats are found through
## their group, so a second vehicle only has to add its own seat node.
func _find_nearest_free_seat() -> DriverSeat:
	var nearest: DriverSeat = null
	var nearest_distance: float = interaction_range

	for node: Node in get_tree().get_nodes_in_group(DriverSeat.GROUP):
		var seat: DriverSeat = node as DriverSeat
		if seat == null or seat.occupied or seat.is_destroyed() or (seat.needs_recovery() and not seat.can_recover()):
			continue

		var distance: float = player.global_position.distance_to(seat.global_position)
		if distance <= nearest_distance:
			nearest = seat
			nearest_distance = distance

	return nearest


func _find_nearest_trunk() -> VehicleTrunk:
	if _occupied_seat != null:
		return null
	var nearest: VehicleTrunk = null
	var nearest_distance: float = trunk_range
	for node: Node in get_tree().get_nodes_in_group(VehicleTrunk.GROUP):
		var trunk: VehicleTrunk = node as VehicleTrunk
		if trunk == null or trunk.is_open:
			continue
		var distance: float = player.global_position.distance_to(trunk.global_position)
		if distance <= nearest_distance:
			nearest = trunk
			nearest_distance = distance
	return nearest


func _find_nearest_fuel_target() -> Node3D:
	if _occupied_seat != null or _equipment == null or not _equipment.has_selected_jerry_can():
		return null
	var nearest: Node3D = null
	var nearest_distance: float = fuel_range
	for node: Node in get_tree().get_nodes_in_group(FuelCache.GROUP):
		var cache: FuelCache = node as FuelCache
		if cache == null or cache.fuel_liters <= 0.0 or not _equipment.selected_jerry_can_has_room():
			continue
		var distance: float = player.global_position.distance_to(cache.global_position)
		if distance <= nearest_distance:
			nearest = cache
			nearest_distance = distance
	for node: Node in get_tree().get_nodes_in_group(VehicleFuel.GROUP):
		var tank: VehicleFuel = node as VehicleFuel
		if (
			tank == null or tank.fuel_liters >= tank.capacity_liters
			or _equipment.selected_jerry_can_fuel_liters() <= 0.0
		):
			continue
		var distance: float = player.global_position.distance_to(tank.global_position)
		if distance <= nearest_distance:
			nearest = tank
			nearest_distance = distance
	return nearest


func _tick_fueling(delta: float) -> void:
	if not is_instance_valid(_fuel_target):
		_fuel_target = null
		return
	if (
		_occupied_seat != null or _equipment == null or not _equipment.has_selected_jerry_can()
		or not Input.is_action_pressed("trunk_interact")
		or player.global_position.distance_to(_fuel_target.global_position) > fuel_range
	):
		_fuel_target = null
		return
	if _equipment.transfer_fuel_to(_fuel_target, FUEL_TRANSFER_RATE_LITERS_PER_SECOND * delta) <= 0.0:
		_fuel_target = null


func _enter(seat: DriverSeat) -> void:
	if seat.occupied or seat.is_destroyed():
		return

	_occupied_seat = seat
	_nearest_seat = null
	seat.set_occupied(true)
	if instruments != null:
		instruments.show_vehicle(seat.get_vehicle())
	if message_label != null and instruments != null:
		message_label.position.y -= 118.0

	player.teleport_to(seat.global_position)
	player.set_active(false)

	# The vehicle's own camera takes the viewport before the walking camera lets
	# go of it, so no frame runs without a current camera. A vehicle without a
	# chase camera simply leaves the walking camera's last frame on screen.
	var seat_camera: DrivingCamera = seat.get_driving_camera()
	if seat_camera != null:
		seat_camera.set_active(true)
	walking_camera.set_active(false)

	# The mouse stays captured while driving so the chase camera can be orbited.
	# The car takes no mouse input of its own, and the keys are what drive it.
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	_show_message("")
	if prompt_label != null:
		prompt_label.visible = false

	vehicle_entered.emit(seat)


func _try_exit() -> void:
	var seat: DriverSeat = _occupied_seat
	if seat == null:
		return

	# Speed first: a refused exit leaves everything as it was, so a rolling car
	# never puts the player out of it.
	if seat.get_speed_kmh() > max_exit_speed_kmh:
		_show_message(moving_message)
		return

	var exit_position: Vector3 = _find_ground(seat.get_exit_position(), seat)
	var seat_camera: DrivingCamera = seat.get_driving_camera()
	if seat_camera != null:
		seat_camera.set_active(false)

	seat.set_occupied(false)
	if message_label != null and instruments != null:
		message_label.position.y += 118.0
	_occupied_seat = null

	player.teleport_to(exit_position)
	var vehicle: Node3D = seat.get_vehicle()
	if vehicle != null:
		walking_camera.prepare_exit(-vehicle.global_basis.z)
	_set_on_foot()
	_show_message("")

	vehicle_exited.emit(seat)


## Gives the player their body and their camera back, and captures the mouse for
## the orbit. The car's own controls are released by set_occupied(false), and its
## camera was switched off by the caller.
func _set_on_foot() -> void:
	if instruments != null:
		instruments.show_vehicle(null)
	player.set_active(true)
	walking_camera.set_active(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


## The seat the player is in, or null while on foot.
func get_occupied_seat() -> DriverSeat:
	return _occupied_seat


## The vehicle the player is in, or null while on foot. Looked up through the
## seat, so this node holds no vehicle of its own.
func get_occupied_vehicle() -> Node3D:
	if _occupied_seat == null:
		return null

	return _occupied_seat.get_vehicle()


## A downward probe from the door, so the player lands on the terrain, the
## highway or a track instead of stepping out into air. The car and the player
## are excluded, so the probe cannot catch either of them.
func _find_ground(position: Vector3, seat: DriverSeat) -> Vector3:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		position + Vector3.UP * ground_probe_height,
		position - Vector3.UP * ground_probe_height
	)

	var vehicle: Node3D = seat.get_vehicle()
	var excluded: Array[RID] = [player.get_rid()]
	if vehicle is CollisionObject3D:
		excluded.append((vehicle as CollisionObject3D).get_rid())
	query.exclude = excluded

	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return position

	var ground: Vector3 = hit["position"]

	return ground + Vector3.UP * ground_clearance


func _show_message(text: String) -> void:
	_message_time_left = 0.0

	if message_label == null:
		return

	message_label.text = text
	message_label.visible = not text.is_empty()

	if not text.is_empty():
		_message_time_left = message_duration


func _tick_message(delta: float) -> void:
	if _message_time_left <= 0.0:
		return

	_message_time_left -= delta
	if _message_time_left <= 0.0:
		_show_message("")


## Fails with one clear error instead of a null dereference per frame.
func _has_references() -> bool:
	var missing: PackedStringArray = PackedStringArray()

	if player == null:
		missing.append("player")
	if walking_camera == null:
		missing.append("walking_camera")
	if prompt_label == null:
		missing.append("prompt_label")
	if message_label == null:
		missing.append("message_label")

	if missing.is_empty():
		return true

	push_error("VehicleInteraction: missing %s on %s." % [", ".join(missing), name])

	return false
