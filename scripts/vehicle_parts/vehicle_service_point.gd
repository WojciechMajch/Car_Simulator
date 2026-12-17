class_name VehicleServicePoint
extends VehicleHood
## Stand-in for a hood on vehicles without an opening one: created at runtime
## at the front of the car, opened and closed with E like a hood but without an
## animation. Vehicles with a real VehicleHood never get one.

## Shorter than a hood's reach so it does not take E from the fuel filler or
## the trunk; the player has to stand at the front of the car.
const REACH: float = 1.8


func _ready() -> void:
	add_to_group(GROUP)


func toggle() -> void:
	is_open = not is_open
