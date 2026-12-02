class_name CarEngine
extends Node
## Engine speed as state with inertia.
##
## engine_rpm moves toward a target each physics frame instead of being
## assigned, so the needle rises and falls gradually. The target blends the
## free-revving target and the driveline speed by clutch engagement, so
## releasing the clutch pulls engine speed toward road speed instead of
## snapping it. A gear change is rev-matched: from the shift until the clutch
## is back in, the engine targets the newly selected gear at the faster
## coupled rate.
##
## Named CarEngine because "Engine" is a native Godot class and cannot be
## used as a script class name.

@export var idle_rpm: float = 900.0
@export var redline_rpm: float = 6500.0
## Convergence rate while the engine free-revs, in 1/s.
@export var rpm_response: float = 3.0
## Convergence rate while the clutch ties the engine to the wheels, in 1/s.
## Much faster than rpm_response: once coupled, the car's inertia rather than
## the engine's sets the speed.
@export var coupled_rpm_response: float = 12.0
## Torque is cut when engine speed is within this many RPM of the redline.
## A band is needed because the convergence is asymptotic, so an exact
## equality test against redline_rpm would never fire.
@export var limiter_band_rpm: float = 50.0
## Braking torque per RPM the governing speed exceeds the redline, applied while
## the clutch is engaged and road speed over-revs the engine.
@export var over_rev_braking_torque_per_rpm: float = 0.05
## Closed-throttle drag torque at the redline, in N*m. Scales linearly with
## engine speed; the caller scales it by how far the throttle is closed.
@export var engine_braking_torque_at_redline: float = 40.0

signal engine_started
signal engine_stopped
signal rpm_changed(rpm: float)

var engine_running: bool = false
var engine_rpm: float = 0.0

## Conditions from outside the engine (shift in progress, neutral, engine off).
var _external_torque_allowed: bool = true

## The speed that governs torque and braking: the wheel-coupled speed blended
## toward the held engine speed by clutch engagement, per design D-12.
var _governing_rpm: float = 0.0
## Engine braking torque for the current over-rev. Zero while in range.
var _over_rev_braking_torque: float = 0.0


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


func get_governing_rpm() -> float:
	return _governing_rpm


func get_over_rev_braking_torque() -> float:
	return _over_rev_braking_torque


## Closed-throttle drag torque at the current engine speed, in N*m.
func get_engine_braking_torque() -> float:
	if not engine_running:
		return 0.0

	return engine_braking_torque_at_redline * clampf(engine_rpm / redline_rpm, 0.0, 1.0)


func is_limiter_active() -> bool:
	# Tests the governing speed, not engine_rpm: engine_rpm's target is clamped to
	# the redline, so testing it could never catch an over-rev coming from the
	# wheels.
	return engine_running and _governing_rpm >= redline_rpm - limiter_band_rpm


func is_torque_allowed() -> bool:
	return engine_running and _external_torque_allowed and not is_limiter_active()


func update(
	delta: float,
	throttle: float,
	driveline_rpm: float,
	engagement: float,
	torque_allowed: bool,
	shift_sync: bool = false
) -> void:
	_external_torque_allowed = torque_allowed

	var previous_rpm: float = engine_rpm
	var target_rpm: float = 0.0
	# A shift is treated as coupled to the driveline even though the clutch is
	# out, so the needle is rev-matched to the gear being selected.
	var speed_coupling: float = 1.0 if shift_sync else clampf(engagement, 0.0, 1.0)

	if engine_running:
		var free_rev_rpm: float = idle_rpm + throttle * (redline_rpm - idle_rpm)
		var blended_rpm: float = lerpf(free_rev_rpm, driveline_rpm, speed_coupling)
		# Clamping the target, not the current value, keeps the initial rise
		# from zero smooth while stopping the engine settling below idle.
		target_rpm = clampf(blended_rpm, idle_rpm, redline_rpm)

	var response_rate: float = lerpf(rpm_response, coupled_rpm_response, speed_coupling)
	var response: float = clampf(response_rate * delta, 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, target_rpm, response)
	engine_rpm = clampf(engine_rpm, 0.0, redline_rpm)

	# Settle a stopped engine at exactly zero instead of approaching it forever.
	if not engine_running and engine_rpm < 1.0:
		engine_rpm = 0.0

	_update_governing_rpm(driveline_rpm, engagement)
	_update_over_rev_braking(engagement)

	if not is_equal_approx(previous_rpm, engine_rpm):
		rpm_changed.emit(engine_rpm)


## With the clutch fully engaged this is exactly the driveline speed, which is
## what the engine is physically forced to turn at. With the clutch released it
## is the held engine speed, which is what a free-revving engine should be
## limited by.
func _update_governing_rpm(driveline_rpm: float, engagement: float) -> void:
	_governing_rpm = lerpf(engine_rpm, driveline_rpm, clampf(engagement, 0.0, 1.0))


func _update_over_rev_braking(engagement: float) -> void:
	var overspeed_rpm: float = _governing_rpm - redline_rpm

	if not engine_running or overspeed_rpm <= 0.0 or engagement <= 0.0:
		_over_rev_braking_torque = 0.0
		return

	_over_rev_braking_torque = overspeed_rpm * over_rev_braking_torque_per_rpm
