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

const GROUP: StringName = &"player_interactions"
## Nodes in this group offer an F action of their own. They implement
## `get_interaction_prompt(interaction) -> String` (empty: not offered),
## `get_interaction_range() -> float` and `interact(interaction)`.
const INTERACTABLE_GROUP: StringName = &"world_interactables"
const RECOVERY_HOLD_SECONDS: float = 2.0
const RECOVERY_PROMPT: String = "Hold F to flip vehicle"
const FUEL_TRANSFER_RATE_LITERS_PER_SECOND: float = 2.5
const TOW_BAR_RADIUS: float = 0.055
const TOW_CONNECTION_DISTANCE: float = 3.5

@export_group("Text")
## Shown while a free vehicle is in range.
@export var enter_prompt: String = "Press F to enter vehicle"
## Shown when an exit is refused because the car is still rolling.
@export var moving_message: String = "Vehicle must be stationary"

@export_group("Interaction")
## How close the player must stand to a seat to be offered it, in m.
@export var interaction_range: float = 3.5
@export_range(0.5, 6.0, 0.1) var scrap_pickup_distance: float = 2.8
## Maximum distance from a car's rear marker for trunk interaction, in m.
@export var trunk_range: float = 3.5
## Maximum distance from a vehicle's hood marker for hood interaction, in m.
@export var hood_range: float = 3.5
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
## Vehicles that belong to this player from the start.
@export var owned_vehicles: Array[Node3D] = []

## The seat the player is sitting in, or null while on foot.
var _occupied_seat: DriverSeat = null
## The free seat offered this frame, or null.
var _nearest_seat: DriverSeat = null
var _offered_pickup: ItemPickup
## An aimed target that wants F held (engine part slots, wrecks to search).
## It implements get_interaction_prompt, get_hold_problem, get_hold_seconds,
## finish_hold and optionally set_aimed.
var _offered_hold: Node
var _held_target: Node
var _hold_seconds: float = 0.0
var _hold_progress: ProgressBar
var _parts_panel: VehiclePartsPanel
var _parts_rig: VehiclePartsRig
var _offered_interactable: Node3D
## A character under the crosshair with talk(); E talks to them on foot.
var _offered_talker: Node
var _equipment: PlayerEquipment
var _interact_requested: bool
var _held_recovery_seat: DriverSeat
var _recovery_seconds: float = 0.0
var _recovery_progress: ProgressBar
var _message_time_left: float = 0.0
var _fuel_target: Node3D
var _towed_vehicle: RigidBody3D
var _tow_bar: RigidBody3D
var _tow_rear_joint: PinJoint3D
var _tow_front_joint: PinJoint3D


func _ready() -> void:
	if not _has_references():
		set_physics_process(false)
		set_process_unhandled_input(false)
		return

	add_to_group(GROUP)
	_equipment = walking_camera.get_node_or_null(^"Equipment") as PlayerEquipment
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
	_hold_progress = _recovery_progress.duplicate() as ProgressBar
	prompt_label.add_child(_hold_progress)
	_hold_progress.hide()
	_parts_panel = VehiclePartsPanel.new()
	prompt_label.get_parent().add_child(_parts_panel)
	_show_message("")
	_set_on_foot()
	for vehicle: Node3D in owned_vehicles:
		if vehicle != null:
			VehicleOwnership.set_owner_id(vehicle, get_peer_id())


func _physics_process(delta: float) -> void:
	_tick_message(delta)
	_tick_fueling(delta)
	_update_tow_bar()
	_update_offered_seat()
	if _interact_requested:
		_interact_requested = false
		if _occupied_seat == null and not _trunk_open():
			_interact_on_foot()
		_update_offered_seat()
	_update_recovery(delta)
	_update_hold(delta)


func _find_aimed_pickup() -> ItemPickup:
	if _equipment == null or not player.active:
		return null
	var origin: Vector3 = walking_camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin,
		origin - walking_camera.global_basis.z * scrap_pickup_distance,
		player.collision_mask | ItemPickup.QUERY_LAYER, [player.get_rid()])
	ray.collide_with_areas = true
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	var pickup := hit.get("collider") as ItemPickup
	if pickup != null and pickup.item != null and not pickup.collected:
		return pickup
	return null


func _update_offered_seat() -> void:
	var previous: DriverSeat = _nearest_seat

	_nearest_seat = null
	_offered_pickup = null
	_offered_interactable = null
	_offered_talker = null
	var hold: Node = null
	if _occupied_seat == null and not _trunk_open():
		_offered_talker = _find_aimed_talker()
		if not is_instance_valid(_held_recovery_seat):
			hold = _find_aimed_hold_target()
			if hold == null:
				_offered_pickup = _find_aimed_pickup()
			if hold == null and _offered_pickup == null:
				_offered_interactable = _find_nearest_interactable()
		if hold == null and _offered_pickup == null and _offered_interactable == null:
			_nearest_seat = _find_nearest_free_seat()
	_set_offered_hold(hold)

	_update_interaction_prompt()

	if _nearest_seat == previous:
		return

	if previous != null:
		seat_unoffered.emit(previous)
	if _nearest_seat != null:
		seat_offered.emit(_nearest_seat)


func _update_interaction_prompt() -> void:
	var prompts: PackedStringArray = []
	if _occupied_seat != null:
		if is_instance_valid(_towed_vehicle):
			prompts.append("Press T to detach tow bar")
		elif _find_nearby_tow_target() != null:
			prompts.append("Press T to tow vehicle")
	elif not _trunk_open():
		if is_instance_valid(_offered_hold):
			prompts.append(String(_offered_hold.call(&"get_interaction_prompt", self)))
		elif _offered_pickup != null:
			prompts.append("Press F to pick up %s" % _offered_pickup.item.item_name)
		elif _offered_interactable != null:
			prompts.append(String(_offered_interactable.call(&"get_interaction_prompt", self)))
		elif _nearest_seat != null:
			if _nearest_seat.can_recover():
				prompts.append(RECOVERY_PROMPT)
			elif not _nearest_seat.needs_recovery():
				prompts.append(enter_prompt)
		var hood: VehicleHood = _find_nearest_hood()
		var fuel_target: Node3D = _fuel_target if is_instance_valid(_fuel_target) else _find_nearest_fuel_target()
		if is_instance_valid(_offered_talker):
			# E talks; hood, fuel and trunk wait until the player looks away.
			prompts.append(String(_offered_talker.call(&"get_interaction_prompt", self)))
			hood = null
			fuel_target = null
		if fuel_target != null and hood == null:
			prompts.append("Hold E to fill Jerry Can" if fuel_target is FuelCache else "Hold E to refuel car")
		if _find_nearest_trunk() != null:
			prompts.append("Shift + E for trunk" if fuel_target != null or hood != null or is_instance_valid(_offered_talker)
				else "Press E to open trunk")
		if hood != null:
			prompts.append("Press E to close hood" if hood.is_open else "Press E to open hood")
	prompt_label.text = "    ·    ".join(prompts)
	prompt_label.visible = not prompts.is_empty()
	_update_parts_panel()


func _trunk_open() -> bool:
	return _equipment != null and _equipment.is_menu_open()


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
	if event.is_action_pressed("tow_vehicle") and _occupied_seat != null:
		get_viewport().set_input_as_handled()
		_toggle_tow()
		return
	if event.is_action_released("trunk_interact"):
		_fuel_target = null
		return
	if event.is_action_pressed("trunk_interact") and _occupied_seat == null:
		get_viewport().set_input_as_handled()
		if _equipment == null:
			return
		if _trunk_open():
			_equipment.close_trunk()
			_equipment.close_shop()
			return
		var prefer_trunk: bool = event is InputEventWithModifiers and event.shift_pressed
		var talker: Node = _find_aimed_talker()
		if not prefer_trunk and talker != null:
			talker.call(&"talk", self)
			return
		var hood: VehicleHood = _find_nearest_hood()
		if not prefer_trunk and hood != null:
			hood.toggle()
			return
		_fuel_target = null if prefer_trunk else _find_nearest_fuel_target()
		if _fuel_target == null:
			_equipment.open_trunk(_find_nearest_trunk())
		return
	if event.is_action_released("interact"):
		_cancel_recovery()
	if not event.is_action_pressed("interact"):
		return

	get_viewport().set_input_as_handled()

	if _occupied_seat != null:
		_try_exit()
		return

	_interact_requested = true


func _interact_on_foot() -> void:
	if is_instance_valid(_offered_hold):
		var problem: String = String(_offered_hold.call(&"get_hold_problem", self))
		if not problem.is_empty():
			_show_message(problem)
			return
		_held_target = _offered_hold
		_hold_seconds = 0.0
		_hold_progress.max_value = float(_held_target.call(&"get_hold_seconds", self))
		_hold_progress.value = 0.0
		_hold_progress.show()
		return
	if _offered_pickup != null:
		if not _offered_pickup.collect(_equipment.inventory):
			_show_message("Inventory full")
		return
	if is_instance_valid(_offered_interactable):
		_offered_interactable.call(&"interact", self)
		return
	if _nearest_seat == null:
		return
	if _nearest_seat.can_recover():
		_held_recovery_seat = _nearest_seat
		_recovery_progress.show()
	elif not _nearest_seat.needs_recovery():
		_enter(_nearest_seat)


## A character under the crosshair within its talk_range: a collider whose
## "talker" meta has talk(). Walls and the counter block the view.
func _find_aimed_talker() -> Node:
	if _equipment == null or not player.active:
		return null
	var origin: Vector3 = walking_camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin, origin - walking_camera.global_basis.z * 8.0,
		player.collision_mask | ItemPickup.QUERY_LAYER, [player.get_rid()])
	ray.collide_with_areas = true
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	var collider: Object = hit.get("collider")
	if collider == null or not collider.has_meta(&"talker"):
		return null
	var talker := collider.get_meta(&"talker") as Node3D
	if talker == null or not talker.has_method(&"talk") or origin.distance_to(hit["position"]) > float(talker.get(&"talk_range")):
		return null
	return talker


## A hold target under the crosshair: an area or body on the query layer that
## has finish_hold (or carries one in its "hold_target" meta).
func _find_aimed_hold_target() -> Node:
	if _equipment == null or not player.active:
		return null
	var origin: Vector3 = walking_camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin,
		origin - walking_camera.global_basis.z * scrap_pickup_distance, ItemPickup.QUERY_LAYER, [player.get_rid()])
	ray.collide_with_areas = true
	# Targets can overlap (ignition coils over spark plugs): of all hit along
	# the ray, take the one whose centre is closest to it.
	var space := player.get_world_3d().direct_space_state
	var direction: Vector3 = -walking_camera.global_basis.z
	var best: Node = null
	var best_offset: float = INF
	var excluded: Array[RID] = [player.get_rid()]
	for attempt in 6:
		ray.exclude = excluded
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			break
		excluded.append(hit["rid"])
		var collider: Object = hit.get("collider")
		var target: Object = collider.get_meta(&"hold_target") if collider != null and collider.has_meta(&"hold_target") else collider
		if not (target is Node and (target as Node).has_method(&"finish_hold")):
			continue
		var center: Vector3 = (collider as Node3D).global_position if collider is Node3D else hit["position"]
		var offset: float = (center - origin).cross(direction).length()
		# A whole-engine target encloses the part targets: any part on the ray wins.
		if target.has_method(&"is_fallback_target"):
			offset += 100.0
		if offset < best_offset and not String(target.call(&"get_interaction_prompt", self)).is_empty():
			best = target
			best_offset = offset
	return best


func _set_offered_hold(target: Node) -> void:
	if target == _offered_hold:
		return
	if is_instance_valid(_offered_hold) and _offered_hold.has_method(&"set_aimed"):
		_offered_hold.call(&"set_aimed", false)
	_offered_hold = target
	if is_instance_valid(target) and target.has_method(&"set_aimed"):
		target.call(&"set_aimed", true)


## Counts a held F on the aimed target; letting go, looking away or a new
## problem (e.g. the engine started) cancels it.
func _update_hold(delta: float) -> void:
	if not is_instance_valid(_held_target):
		_cancel_hold()
		return
	if (
		_occupied_seat != null or _offered_hold != _held_target or not Input.is_action_pressed("interact")
		or not String(_held_target.call(&"get_hold_problem", self)).is_empty()
	):
		_cancel_hold()
		return
	_hold_seconds += delta
	_hold_progress.value = _hold_seconds
	if _hold_seconds + 0.000001 >= _hold_progress.max_value:
		var target: Node = _held_target
		_cancel_hold()
		_show_message(String(target.call(&"finish_hold", self)))
		_update_offered_seat()


func _cancel_hold() -> void:
	_held_target = null
	_hold_seconds = 0.0
	if _hold_progress != null:
		_hold_progress.value = 0.0
		_hold_progress.hide()


## How far the current hold has come, 0..1 (0 when nothing is held).
func get_hold_progress() -> float:
	if not is_instance_valid(_held_target) or _hold_progress.max_value <= 0.0:
		return 0.0
	return clampf(_hold_seconds / _hold_progress.max_value, 0.0, 1.0)


## The engine part list while standing at an open hood.
func _update_parts_panel() -> void:
	if _parts_panel == null:
		return
	var state: VehiclePartsState = null
	if _occupied_seat == null and not _trunk_open():
		var hood: VehicleHood = _find_nearest_hood()
		if hood != null and hood.is_open:
			state = VehiclePartsState.of(hood.get_parent())
	var aimed: StringName = (_offered_hold as VehiclePartTarget).slot_id if _offered_hold is VehiclePartTarget else &""
	_parts_panel.show_state(state, aimed)
	# The open engine bay shows which empty slots the selected item fits.
	var rig: VehiclePartsRig = VehiclePartsRig.of(state.vehicle()) if state != null else null
	if rig != _parts_rig and is_instance_valid(_parts_rig):
		_parts_rig.set_held_item(null)
		_parts_rig.set_focus(&"")
	_parts_rig = rig
	if rig != null:
		var inventory: PlayerInventory = _equipment.inventory if _equipment != null else null
		rig.set_held_item(inventory.item_at(inventory.selected) if inventory != null else null)
		rig.set_focus(_parts_panel.focused)


## The closest free seat the player can reach, or null. Seats are found through
## their group, so a second vehicle only has to add its own seat node.
func _find_nearest_free_seat() -> DriverSeat:
	var nearest: DriverSeat = null
	var nearest_distance: float = interaction_range

	for node: Node in get_tree().get_nodes_in_group(DriverSeat.GROUP):
		var seat: DriverSeat = node as DriverSeat
		if seat == null or seat.occupied or seat.is_destroyed() or (seat.needs_recovery() and not seat.can_recover()):
			continue
		if not VehicleOwnership.can_drive(seat.get_vehicle(), get_peer_id()):
			continue

		var distance: float = player.global_position.distance_to(seat.global_position)
		if distance <= nearest_distance:
			nearest = seat
			nearest_distance = distance

	return nearest


func _find_nearest_interactable() -> Node3D:
	var nearest: Node3D = null
	var nearest_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group(INTERACTABLE_GROUP):
		var target := node as Node3D
		if target == null or not target.is_visible_in_tree():
			continue
		var distance: float = player.global_position.distance_to(target.global_position)
		if distance > float(target.call(&"get_interaction_range")) or distance >= nearest_distance:
			continue
		if String(target.call(&"get_interaction_prompt", self)).is_empty():
			continue
		nearest = target
		nearest_distance = distance
	return nearest


func _find_nearest_trunk() -> VehicleTrunk:
	if _occupied_seat != null:
		return null
	var nearest: VehicleTrunk = null
	var nearest_distance: float = trunk_range
	for node: Node in get_tree().get_nodes_in_group(VehicleTrunk.GROUP):
		var trunk: VehicleTrunk = node as VehicleTrunk
		if trunk == null or trunk.is_open or VehicleOwnership.is_for_sale(trunk.get_parent()):
			continue
		var distance: float = player.global_position.distance_to(trunk.global_position)
		if distance <= nearest_distance:
			nearest = trunk
			nearest_distance = distance
	return nearest


func _find_nearest_hood() -> VehicleHood:
	if _occupied_seat != null:
		return null
	var nearest: VehicleHood = null
	var nearest_distance: float = hood_range
	for node: Node in get_tree().get_nodes_in_group(VehicleHood.GROUP):
		var hood: VehicleHood = node as VehicleHood
		if hood == null or VehicleOwnership.is_for_sale(hood.get_parent()):
			continue
		var distance: float = player.global_position.distance_to(hood.global_position)
		if hood is VehicleServicePoint and distance > VehicleServicePoint.REACH:
			continue
		if distance <= nearest_distance:
			nearest = hood
			nearest_distance = distance
	return nearest


func _find_nearest_fuel_target() -> Node3D:
	if _occupied_seat != null or _equipment == null:
		return null
	var can := _equipment.equipped_item as EquippedJerryCan
	if can == null:
		return null
	var nearest: Node3D = null
	var nearest_distance: float = fuel_range
	for node: Node in get_tree().get_nodes_in_group(FuelCache.GROUP):
		var cache: FuelCache = node as FuelCache
		if cache == null or cache.fuel_liters <= 0.0 or not can.has_room():
			continue
		var distance: float = player.global_position.distance_to(cache.global_position)
		if distance <= nearest_distance:
			nearest = cache
			nearest_distance = distance
	for node: Node in get_tree().get_nodes_in_group(VehicleFuel.GROUP):
		var tank: VehicleFuel = node as VehicleFuel
		if (
			tank == null or VehicleOwnership.is_for_sale(tank.get_parent())
			or tank.fuel_liters >= tank.capacity_liters
			or can.fuel_liters() <= 0.0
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
	var can: EquippedJerryCan = _equipment.equipped_item as EquippedJerryCan if _equipment != null else null
	if (
		_occupied_seat != null or can == null or _trunk_open()
		or not Input.is_action_pressed("trunk_interact")
		or player.global_position.distance_to(_fuel_target.global_position) > fuel_range
	):
		_fuel_target = null
		return
	if can.transfer_fuel(_fuel_target, FUEL_TRANSFER_RATE_LITERS_PER_SECOND * delta) <= 0.0:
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
	_detach_tow()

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


## The car on this player's tow bar, or null.
func get_towed_vehicle() -> RigidBody3D:
	return _towed_vehicle if is_instance_valid(_towed_vehicle) else null


## The id this player owns vehicles and trades as.
func get_peer_id() -> int:
	return VehicleOwnership.local_peer_id(self)


func get_equipment() -> PlayerEquipment:
	return _equipment


## Shows a short message on the interaction HUD, for other systems to report to
## the player (e.g. a refused purchase).
func show_message(text: String) -> void:
	_show_message(text)


## The seat the player is in, or null while on foot.
func get_occupied_seat() -> DriverSeat:
	return _occupied_seat


## The vehicle the player is in, or null while on foot. Looked up through the
## seat, so this node holds no vehicle of its own.
func get_occupied_vehicle() -> Node3D:
	if _occupied_seat == null:
		return null

	return _occupied_seat.get_vehicle()


func _toggle_tow() -> void:
	if is_instance_valid(_towed_vehicle):
		_detach_tow()
		return
	var target: RigidBody3D = _find_nearby_tow_target()
	if target == null:
		return
	_towed_vehicle = target
	var towing_vehicle: Node3D = get_occupied_vehicle()
	var rear_anchor: Vector3 = _get_vehicle_tow_anchor(towing_vehicle, false)
	var front_anchor: Vector3 = _get_vehicle_tow_anchor(target, true)
	_create_tow_bar(rear_anchor, front_anchor, towing_vehicle as RigidBody3D, target)
	if target.has_method("set_being_towed"):
		target.set_being_towed(true)


func _detach_tow() -> void:
	if is_instance_valid(_towed_vehicle) and _towed_vehicle.has_method("set_being_towed"):
		_towed_vehicle.set_being_towed(false)
	_towed_vehicle = null
	if is_instance_valid(_tow_bar):
		_tow_bar.queue_free()
	if is_instance_valid(_tow_rear_joint):
		_tow_rear_joint.queue_free()
	if is_instance_valid(_tow_front_joint):
		_tow_front_joint.queue_free()
	_tow_bar = null
	_tow_rear_joint = null
	_tow_front_joint = null


func _find_nearby_tow_target() -> RigidBody3D:
	if _occupied_seat == null:
		return null
	var towing_vehicle: Node3D = _occupied_seat.get_vehicle()
	if towing_vehicle == null:
		return null
	var rear_anchor: Vector3 = _get_vehicle_tow_anchor(towing_vehicle, false)
	var nearest_target: RigidBody3D
	var nearest_distance: float = TOW_CONNECTION_DISTANCE
	for node: Node in get_tree().get_nodes_in_group(&"towable_vehicles"):
		var target: RigidBody3D = node as RigidBody3D
		if target == null or target == towing_vehicle or target.has_method("is_destroyed") and target.is_destroyed():
			continue
		if VehicleOwnership.is_for_sale(target):
			continue
		var front_anchor: Vector3 = _get_vehicle_tow_anchor(target, true)
		var distance: float = rear_anchor.distance_to(front_anchor)
		if distance <= nearest_distance:
			nearest_target = target
			nearest_distance = distance
	return nearest_target


## Returns the middle of the chassis' front or rear edge in world space.
## Collision bounds vary with the vehicle model, so the bar ends at each car's
## actual body edge instead of using one guessed offset for every vehicle.
func _get_vehicle_tow_anchor(vehicle: Node3D, at_front: bool) -> Vector3:
	var chassis: CollisionShape3D = vehicle.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if chassis == null or chassis.shape == null:
		return vehicle.to_global(Vector3(0.0, 1.1, -2.7 if at_front else 2.7))
	var debug_mesh: Mesh = chassis.shape.get_debug_mesh()
	if debug_mesh == null:
		return vehicle.to_global(Vector3(0.0, 1.1, -2.7 if at_front else 2.7))
	var shape_bounds: AABB = debug_mesh.get_aabb()
	var vehicle_bounds: AABB
	var has_bounds: bool = false
	for corner_index: int in range(8):
		var corner := Vector3(
			shape_bounds.end.x if corner_index % 2 == 1 else shape_bounds.position.x,
			shape_bounds.end.y if (corner_index / 2) % 2 == 1 else shape_bounds.position.y,
			shape_bounds.end.z if corner_index >= 4 else shape_bounds.position.z
		)
		var vehicle_point: Vector3 = vehicle.to_local(chassis.to_global(corner))
		if has_bounds:
			vehicle_bounds = vehicle_bounds.expand(vehicle_point)
		else:
			vehicle_bounds = AABB(vehicle_point, Vector3.ZERO)
			has_bounds = true
	var z: float = vehicle_bounds.position.z if at_front else vehicle_bounds.end.z
	var y: float = vehicle_bounds.position.y + vehicle_bounds.size.y * 0.5
	var local_anchor := Vector3(
		vehicle_bounds.position.x + vehicle_bounds.size.x * 0.5,
		y,
		z
	)
	return vehicle.to_global(local_anchor)


func _create_tow_bar(
	rear_anchor: Vector3, front_anchor: Vector3, towing_vehicle: RigidBody3D, target: RigidBody3D
) -> void:
	if towing_vehicle == null or target == null:
		return
	var separation: Vector3 = front_anchor - rear_anchor
	var bar_length: float = maxf(separation.length(), TOW_BAR_RADIUS * 2.0)
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = TOW_BAR_RADIUS
	mesh.bottom_radius = TOW_BAR_RADIUS
	mesh.height = bar_length
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.48, 0.51, 0.54)
	material.metallic = 0.82
	material.roughness = 0.28
	var bar_body := RigidBody3D.new()
	bar_body.name = "TowBarBody"
	bar_body.mass = 8.0
	bar_body.gravity_scale = 0.0
	bar_body.collision_layer = 0
	bar_body.collision_mask = 0
	bar_body.continuous_cd = true
	bar_body.global_transform = Transform3D(
		Basis(Quaternion(Vector3.UP, separation.normalized())),
		(rear_anchor + front_anchor) * 0.5
	)
	_tow_bar = bar_body
	var bar_mesh := MeshInstance3D.new()
	bar_mesh.name = "MetalRod"
	bar_mesh.mesh = mesh
	bar_mesh.material_override = material
	bar_body.add_child(bar_mesh)
	var bar_collision := CollisionShape3D.new()
	var collision_capsule := CapsuleShape3D.new()
	collision_capsule.radius = TOW_BAR_RADIUS
	collision_capsule.height = bar_length
	bar_collision.shape = collision_capsule
	bar_body.add_child(bar_collision)
	add_child(bar_body)
	_tow_rear_joint = _create_tow_joint("TowRearJoint", towing_vehicle, bar_body, rear_anchor)
	_tow_front_joint = _create_tow_joint("TowFrontJoint", bar_body, target, front_anchor)


func _create_tow_joint(
	joint_name: String, body_a: RigidBody3D, body_b: RigidBody3D, anchor: Vector3
) -> PinJoint3D:
	var joint := PinJoint3D.new()
	joint.name = joint_name
	add_child(joint)
	joint.global_position = anchor
	joint.node_a = joint.get_path_to(body_a)
	joint.node_b = joint.get_path_to(body_b)
	return joint


func _update_tow_bar() -> void:
	if not is_instance_valid(_towed_vehicle):
		if _towed_vehicle != null:
			_detach_tow()
		return
	var towing_vehicle: Node3D = get_occupied_vehicle()
	if towing_vehicle == null:
		_detach_tow()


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
