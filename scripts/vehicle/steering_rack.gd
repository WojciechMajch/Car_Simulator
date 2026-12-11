class_name SteeringRack
extends RefCounted
## Physical rack angle in radians. A keyboard press travels along a progressive
## curve so time held controls angle, even while the car is stationary.
const INITIAL_TRAVEL_RATE: float = 0.62
const PROGRESSIVE_TRAVEL: float = 1.0 - INITIAL_TRAVEL_RATE

var angle: float = 0.0


func advance(
	delta: float, input: float, lock: float, lock_time: float,
	return_speed: float, reversal_speed: float, counter_speed: float
) -> void:
	if is_zero_approx(input):
		# Return briskly from large angles and ease into the final few degrees.
		var return_factor: float = lerpf(0.28, 1.0, smoothstep(0.0, 0.34, absf(angle)))
		angle = move_toward(angle, 0.0, return_speed * return_factor * delta)
		return

	var direction: float = signf(input)
	var target: float = lock * absf(input)
	var remaining: float = delta
	if direction * angle < 0.0:
		var unwind_speed: float = maxf(reversal_speed, counter_speed)
		var time_to_center: float = absf(angle) / unwind_speed
		angle = move_toward(angle, 0.0, unwind_speed * remaining)
		remaining -= minf(remaining, time_to_center)
		if remaining <= 0.0:
			return

	var position: float = absf(angle)
	if position > target:
		angle = move_toward(angle, direction * target, return_speed * remaining)
		return

	# Invert the travel curve to resume from the current angle. Advancing its
	# time parameter makes the result independent of physics tick frequency.
	var fraction: float = clampf(position / lock, 0.0, 1.0)
	var progress: float = (
		sqrt(INITIAL_TRAVEL_RATE * INITIAL_TRAVEL_RATE + 4.0 * PROGRESSIVE_TRAVEL * fraction)
		- INITIAL_TRAVEL_RATE
	) / (2.0 * PROGRESSIVE_TRAVEL)
	progress = minf(progress + remaining / lock_time, 1.0)
	var curved: float = lock * progress * (INITIAL_TRAVEL_RATE + PROGRESSIVE_TRAVEL * progress)
	var next: float = maxf(curved, position + counter_speed * remaining)
	angle = direction * minf(next, target)
