class_name VehicleEngineBay
extends Marker3D
## The engine bay of a vehicle: a box centred on this marker (in the space of
## its parent, the car model) that every fitted engine stays inside, so it
## clears the hood, fenders, grille, firewall and front wheels. The mount
## transforms in VehicleEngineFit are made to fit it (tools/fit_engine_bays.gd)
## and tools/test_engine_swap.gd checks them against it.

@export var size: Vector3 = Vector3(0.8, 0.5, 0.8)


## The bay in the parent's space.
func bounds() -> AABB:
	return AABB(position - size * 0.5, size)
