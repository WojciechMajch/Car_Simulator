class_name Clutch
extends Node
## Clutch engagement as a value from 0.0 (fully released) to 1.0 (fully engaged).
## The player's clutch input asks for 0.0, and engagement moves there at
## clutch_engagement_rate, so the clutch bites progressively instead of snapping.
##
## The shift gate threshold lives on Transmission (shift_clutch_threshold), so
## this component only reports engagement and does not decide anything.

@export var clutch_engagement_rate: float = 4.0

signal engagement_changed(value: float)

var engagement: float = 1.0


func update(delta: float, input_strength: float) -> void:
	var target_engagement: float = 1.0 - input_strength
	var previous_engagement: float = engagement

	engagement = move_toward(engagement, target_engagement, clutch_engagement_rate * delta)

	if not is_equal_approx(previous_engagement, engagement):
		engagement_changed.emit(engagement)


func get_engagement() -> float:
	return engagement
