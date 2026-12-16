class_name VehicleOwnership
extends RefCounted
## Who owns a vehicle, stored as metadata on the vehicle body so the vehicle
## scenes and their scripts stay untouched.
##
## Owner ids: `NOBODY` for cars placed in the world (anyone may drive them, no
## one may sell them), `JUNKYARD` for cars on display, otherwise the owning
## player's multiplayer peer id (1 when playing alone).

const META: StringName = &"owner_id"
const NOBODY: int = 0
const JUNKYARD: int = -1


static func get_owner_id(vehicle: Node) -> int:
	if vehicle == null:
		return NOBODY
	return int(vehicle.get_meta(META, NOBODY))


static func set_owner_id(vehicle: Node, owner_id: int) -> void:
	if vehicle == null:
		return
	if owner_id == NOBODY:
		vehicle.remove_meta(META)
	else:
		vehicle.set_meta(META, owner_id)


static func is_owned_by(vehicle: Node, peer_id: int) -> bool:
	return peer_id > 0 and get_owner_id(vehicle) == peer_id


static func is_for_sale(vehicle: Node) -> bool:
	return get_owner_id(vehicle) == JUNKYARD


## Unowned and own cars can be driven; cars on display cannot.
static func can_drive(vehicle: Node, peer_id: int) -> bool:
	var owner_id: int = get_owner_id(vehicle)
	return owner_id == NOBODY or owner_id == peer_id


## The peer id the local player trades and owns vehicles as.
static func local_peer_id(context: Node) -> int:
	if context == null or not context.is_inside_tree() or context.multiplayer == null:
		return 1
	return context.multiplayer.get_unique_id()
