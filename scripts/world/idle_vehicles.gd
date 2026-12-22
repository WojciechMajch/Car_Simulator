class_name IdleVehicles
extends Node
## Pauses every empty, parked vehicle that no player is near: its scripts stop
## and its body turns static, so it stays solid and stays where it is. A parked
## car costs as much per physics tick as a driven one, and the map has dozens.
##
## A vehicle wakes as soon as a player, or another vehicle on the move, comes
## within `wake_distance`.

const CHECK_INTERVAL: float = 0.1
## Slower than this counts as standing still, in m/s.
const STILL_SPEED: float = 0.15

## In m, from the player on foot or the vehicle they sit in.
@export_range(10.0, 500.0, 1.0, "suffix:m") var wake_distance: float = 22.0
## Seconds a vehicle must stand still first, so it settles on its springs.
@export_range(0.0, 60.0, 0.5, "suffix:s") var settle_time: float = 1.5

var _still_for: Dictionary[RigidBody3D, float] = {}
var _until_check: float = 0.0


func _physics_process(delta: float) -> void:
	_until_check -= delta
	if _until_check > 0.0:
		return
	_until_check = CHECK_INTERVAL
	var wakers: Array[Vector3] = []
	for node: Node in get_tree().get_nodes_in_group(VehicleInteraction.GROUP):
		var interaction := node as VehicleInteraction
		if interaction == null or not is_instance_valid(interaction.player):
			continue
		var ride: Node3D = interaction.get_occupied_vehicle()
		wakers.append(ride.global_position if ride != null else interaction.player.global_position)
	if wakers.is_empty():
		return
	for node: Node in get_tree().get_nodes_in_group(DriverSeat.GROUP):
		var moving := (node as DriverSeat).get_vehicle() as RigidBody3D
		if moving != null and moving.linear_velocity.length() > STILL_SPEED:
			wakers.append(moving.global_position)

	var still: Dictionary[RigidBody3D, float] = {}
	for node: Node in get_tree().get_nodes_in_group(DriverSeat.GROUP):
		var seat := node as DriverSeat
		var body := seat.get_vehicle() as RigidBody3D if seat != null else null
		if body == null:
			continue
		if not _can_rest(seat, body, wakers):
			body.process_mode = Node.PROCESS_MODE_INHERIT
			continue
		still[body] = _still_for.get(body, 0.0) + CHECK_INTERVAL
		if still[body] > settle_time:
			body.disable_mode = CollisionObject3D.DISABLE_MODE_MAKE_STATIC
			body.process_mode = Node.PROCESS_MODE_DISABLED
	_still_for = still


func _can_rest(seat: DriverSeat, body: RigidBody3D, wakers: Array[Vector3]) -> bool:
	if seat.occupied or body.linear_velocity.length() > STILL_SPEED:
		return false
	var drivetrain := body.get("drivetrain") as Drivetrain
	if drivetrain != null and drivetrain.is_engine_running():
		return false
	for waker: Vector3 in wakers:
		if waker.distance_squared_to(body.global_position) < wake_distance * wake_distance:
			return false
	return true
