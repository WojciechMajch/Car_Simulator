class_name CarEngine
extends Node
## Engine speed as state with inertia.
##
## engine_rpm moves toward a target each physics frame at a rate set by
## rpm_response instead of being assigned, so the needle rises and falls
## gradually. The target blends the free-revving target and the driveline
## speed by clutch engagement, so releasing the clutch pulls engine speed
## toward road speed instead of snapping it.
##
## Named CarEngine because "Engine" is a native Godot class and cannot be
## used as a script class name.

@export var idle_rpm: float = 900.0
@export var redline_rpm: float = 6500.0
@export var rpm_response: float = 3.0
## Torque is cut when engine speed is within this many RPM of the redline.
## A band is needed because the convergence is asymptotic, so an exact
## equality test against redline_rpm would never fire.
@export var limiter_band_rpm: float = 50.0

signal engine_started
signal engine_stopped
signal rpm_changed(rpm: float)

var engine_running: bool = false
var engine_rpm: float = 0.0

## Conditions from outside the engine (shift in progress, neutral, engine off).
var _external_torque_allowed: bool = true


func set_running(running: bool) -> void:
	if running == engine_running:
		return

	engine_running = running

	if engine_running:
		engine_started.emit()
	else:
		engine_stopped.emit()


func toggle_running() -> void:
	set_running(not engine_running)


func is_running() -> bool:
	return engine_running


func get_rpm() -> float:
	return engine_rpm


func is_limiter_active() -> bool:
	return engine_running and engine_rpm >= redline_rpm - limiter_band_rpm


func is_torque_allowed() -> bool:
	return engine_running and _external_torque_allowed and not is_limiter_active()


func update(
	delta: float,
	throttle: float,
	driveline_rpm: float,
	engagement: float,
	torque_allowed: bool
) -> void:
	_external_torque_allowed = torque_allowed

	var previous_rpm: float = engine_rpm
	var target_rpm: float = 0.0

	if engine_running:
		var free_rev_rpm: float = idle_rpm + throttle * (redline_rpm - idle_rpm)
		var blended_rpm: float = lerpf(
			free_rev_rpm, driveline_rpm, clampf(engagement, 0.0, 1.0)
		)
		# Clamping the target, not the current value, keeps the initial rise
		# from zero smooth while stopping the engine settling below idle.
		target_rpm = clampf(blended_rpm, idle_rpm, redline_rpm)

	var response: float = clampf(rpm_response * delta, 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, target_rpm, response)
	engine_rpm = clampf(engine_rpm, 0.0, redline_rpm)

	# Settle a stopped engine at exactly zero instead of approaching it forever.
	if not engine_running and engine_rpm < 1.0:
		engine_rpm = 0.0

	if not is_equal_approx(previous_rpm, engine_rpm):
		rpm_changed.emit(engine_rpm)
