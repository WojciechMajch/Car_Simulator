class_name EquippedItem
extends RefCounted

## Definitions attach behavior to the same slot and view lifecycle. Passive
## items use the defaults, while tools override the actions they support.

func primary_action() -> void:
	pass


func secondary_action() -> void:
	pass


func tick(_delta: float) -> void:
	pass


func animate(_delta: float, _aiming: bool) -> void:
	pass


func aim_weight() -> float:
	return 0.0


func status_text() -> String:
	return ""
