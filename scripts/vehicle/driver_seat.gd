class_name DriverSeat
extends Marker3D
## The driver's position in one vehicle, and the only thing VehicleInteraction
## talks to.
##
## Everything vehicle-specific lives here, so a second vehicle needs nothing more
## than its own seat node with this script: the interaction code finds seats in
## `GROUP` and never reads the vehicle's own script. The seat hands the controls
## over and takes them back; it never touches the engine, so the engine keeps
## whatever state it had when the player steps out.
##
## The seat also resolves the vehicle and the vehicle's chase camera itself, so
## no other node holds a reference to a particular car. The interaction only ever
## deals with the seat it was offered or is sitting in.

## Group every seat registers in, so the interaction code finds them all.
const GROUP: StringName = &"driver_seats"
const KMH_PER_MS: float = 3.6

## Vehicle this seat belongs to. Left empty on purpose in the scene: the parent
## is used then, so dropping the seat under any vehicle wires it. The car is a
## RigidBody3D; any Node3D with a linear_velocity works, and one that has
## set_controls_enabled() is locked while nobody sits here.
@export var vehicle: Node3D
## Where the player stands when leaving, in the vehicle's local space: just
## outside the driver's door. VehicleInteraction drops it onto the ground.
@export var exit_offset: Vector3 = Vector3(-2.0, 2.2, -0.4)

## True while the player sits here. Set by VehicleInteraction.
var occupied: bool = false

## The vehicle's own chase camera, found among its children. Null for a vehicle
## that has none; the seat then simply leaves the camera side to the caller.
var _driving_camera: DrivingCamera = null


func _ready() -> void:
	add_to_group(GROUP)

	if vehicle == null:
		vehicle = get_parent() as Node3D

	if vehicle == null:
		push_error("DriverSeat: no vehicle assigned and no parent on %s." % name)
		return

	_driving_camera = _find_driving_camera()

	# A car in the scene starts with nobody in it, so it is parked from the first
	# frame instead of answering keys until someone enters once.
	set_occupied(false)


## The body this seat belongs to.
func get_vehicle() -> Node3D:
	return vehicle


## The chase camera that belongs to this vehicle, so the interaction code never
## has to know which car it is talking to.
func get_driving_camera() -> DrivingCamera:
	return _driving_camera


## Road speed of the vehicle in km/h, the unit the exit check is written in.
## Read through get() so a seat can sit on a body without linear_velocity.
func get_speed_kmh() -> float:
	if vehicle == null:
		return 0.0

	var velocity: Variant = vehicle.get("linear_velocity")
	if velocity is Vector3:
		var road_velocity: Vector3 = velocity
		return road_velocity.length() * KMH_PER_MS

	return 0.0


## World position of the door, before the ground probe snaps it down.
func get_exit_position() -> Vector3:
	if vehicle == null:
		return global_position

	return vehicle.to_global(exit_offset)


func is_destroyed() -> bool:
	return vehicle != null and vehicle.has_method("is_destroyed") and vehicle.is_destroyed()


func needs_recovery() -> bool:
	return vehicle != null and vehicle.has_method("needs_manual_recovery") and vehicle.needs_manual_recovery()


func can_recover() -> bool:
	return (
		not occupied and vehicle != null and vehicle.has_method("can_manually_recover")
		and vehicle.can_manually_recover()
	)


func recover() -> bool:
	return can_recover() and vehicle.begin_manual_recovery()


## Marks the seat taken or free. The vehicle's own controls follow, so driving
## input reaches the car only while someone sits here.
func set_occupied(value: bool) -> void:
	occupied = value

	if vehicle != null and vehicle.has_method("set_controls_enabled"):
		vehicle.set_controls_enabled(value)


## The vehicle's chase camera is looked up once, from the vehicle itself, so a
## vehicle scene only has to carry its camera as a child.
func _find_driving_camera() -> DrivingCamera:
	if vehicle == null:
		return null

	for child: Node in vehicle.get_children():
		var camera: DrivingCamera = child as DrivingCamera
		if camera != null:
			return camera

	return null
