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
## Stalling is the other side of that link: while the clutch is engaged the
## engine is dragged toward the driveline speed, and only its own torque, scaled
## by throttle, holds it up. Staying below stall_rpm for stall_duration stalls
## the engine, which then makes no torque and runs down to zero. The stall is
## remembered in _stalled and reported by is_stalled(), so the drivetrain can
## tell a stall from an engine switched off with the key.
##
## Named CarEngine because "Engine" is a native Godot class and cannot be
## used as a script class name.

@export var idle_rpm: float = 900.0
@export var redline_rpm: float = 6500.0

@export_group("Acceleration Modes")
## Highest engine speed light acceleration may reach, in RPM. Light is the
## default acceleration mode, so the car pulls away gently and holds this speed
## in every gear instead of running to the redline. Hard acceleration removes
## the cap.
@export var light_acceleration_rpm: float = 3200.0
## Convergence rate while the engine free-revs, in 1/s.
@export var rpm_response: float = 3.0
## Convergence rate while engine speed falls toward a lower target, in 1/s.
## Faster than rpm_response, so closing the throttle sheds revs in the time an
## engine really takes instead of letting the needle hang. Coupled running is
## unaffected: there the driveline sets the fall, at coupled_rpm_response.
@export var rpm_fall_response: float = 8.0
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
## engine speed; the caller scales it by how far the throttle is closed. High
## enough that lifting off actually sheds revs - the car, not the needle, sets
## the rate while the clutch is engaged.
@export var engine_braking_torque_at_redline: float = 80.0

@export_group("Stalling")
## Engine speed the engine's own torque can hold against an engaged clutch at
## full throttle, in RPM. Scaled by throttle, so a held-throttle launch survives
## while a closed-throttle clutch dump stalls.
@export var throttle_support_rpm: float = 1500.0
## Engine speed below which a coupled engine counts as stalled, in RPM.
@export var stall_rpm: float = 900.0
## How long engine speed must stay below stall_rpm before the engine stalls, in
## seconds. One frame of dip is not a stall.
@export var stall_duration: float = 0.25

signal engine_started
signal engine_stopped
signal engine_stalled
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
## Seconds engine speed has spent below stall_rpm while coupled to the wheels.
var _stall_timer: float = 0.0
## Set by stall() and cleared by set_running(true), so a stall can be told
## apart from an engine switched off with the key.
var _stalled: bool = false
## True while light acceleration limits the engine, which is the default.
var _light_acceleration: bool = true


## Replaces the engine's settings with an `EngineSpecs` resource. Called by the
## drivetrain when the vehicle supplies one, so a different engine is a different
## resource instead of a different node or script.
func apply_specs(specs: EngineSpecs) -> void:
	idle_rpm = specs.idle_rpm
	redline_rpm = specs.redline_rpm
	light_acceleration_rpm = specs.light_acceleration_rpm
	rpm_response = specs.rpm_response
	rpm_fall_response = specs.rpm_fall_response
	coupled_rpm_response = specs.coupled_rpm_response
	limiter_band_rpm = specs.limiter_band_rpm
	over_rev_braking_torque_per_rpm = specs.over_rev_braking_torque_per_rpm
	engine_braking_torque_at_redline = specs.engine_braking_torque_at_redline
	throttle_support_rpm = specs.throttle_support_rpm
	stall_rpm = specs.stall_rpm
	stall_duration = specs.stall_duration


func set_running(running: bool) -> void:
	if running == engine_running:
		return

	engine_running = running
	_stall_timer = 0.0

	if engine_running:
		_stalled = false
		engine_started.emit()
	else:
		engine_stopped.emit()


func toggle_running() -> void:
	set_running(not engine_running)


## Switches a running engine off and reports why: no torque, RPM running down
## to zero, and _stalled set so the drivetrain brakes the rolling car. An engine
## switched off with the key ends in the same state minus _stalled, and coasts.
func stall() -> void:
	if not engine_running:
		return

	set_running(false)
	_stalled = true
	engine_stalled.emit()


## Switches the acceleration mode: light caps engine speed at
## light_acceleration_rpm, hard runs to redline_rpm. The cap is enforced the same
## way the redline is - by cutting torque, not by limiting the road speed - so
## the car settles at the speed that mode allows in the gear it is in.
func set_light_acceleration(light: bool) -> void:
	_light_acceleration = light


func is_light_acceleration() -> bool:
	return _light_acceleration


## The engine speed the current acceleration mode may not exceed, in RPM.
func get_rev_limit_rpm() -> float:
	return light_acceleration_rpm if _light_acceleration else redline_rpm


func is_running() -> bool:
	return engine_running


## True after stall() and until set_running(true), unlike is_running(), which is
## also false for an engine stopped with the key.
func is_stalled() -> bool:
	return _stalled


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


## Broad midrange torque with a progressive cut near the selected rev limit.
func get_drive_torque_scale() -> float:
	var rpm_fraction: float = engine_rpm / redline_rpm
	var torque_shape: float = (
		lerpf(0.74, 1.0, smoothstep(0.08, 0.52, rpm_fraction))
		* lerpf(1.0, 0.85, smoothstep(0.65, 1.0, rpm_fraction))
	)
	var limit: float = get_rev_limit_rpm() - get_limiter_band_rpm()
	return torque_shape * (1.0 - smoothstep(limit * 0.92, limit, _governing_rpm))


func is_limiter_active() -> bool:
	# Tests the governing speed, not engine_rpm: engine_rpm's target is clamped to
	# the rev limit, so testing it could never catch an over-rev coming from the
	# wheels.
	return engine_running and _governing_rpm >= get_rev_limit_rpm() - get_limiter_band_rpm()


## How far below the rev limit the limiter fires, in RPM. Only the redline needs
## the band, because engine speed only approaches it asymptotically. Light
## acceleration holds its limit exactly, so the car reaches
## light_acceleration_rpm in every gear instead of settling a band below it.
func get_limiter_band_rpm() -> float:
	return 0.0 if _light_acceleration else limiter_band_rpm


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
	var rev_limit_rpm: float = get_rev_limit_rpm()
	var target_rpm: float = 0.0
	# A shift is treated as coupled to the driveline even though the clutch is
	# out, so the needle is rev-matched to the gear being selected.
	var speed_coupling: float = 1.0 if shift_sync else clampf(engagement, 0.0, 1.0)

	if engine_running:
		var free_rev_rpm: float = idle_rpm + throttle * (rev_limit_rpm - idle_rpm)
		var blended_rpm: float = lerpf(free_rev_rpm, driveline_rpm, speed_coupling)
		# Clamping the target, not the current value, keeps the initial rise
		# from zero smooth. The floor is the speed the engine's own torque
		# supports rather than idle_rpm: at closed throttle nothing holds it
		# up, so a slow driveline drags the engine down through the stall speed.
		var supported_rpm: float = throttle_support_rpm * clampf(throttle, 0.0, 1.0)
		target_rpm = clampf(blended_rpm, supported_rpm, rev_limit_rpm)

	var response_rate: float = lerpf(rpm_response, coupled_rpm_response, speed_coupling)

	# Falling toward a lower target is quicker than rising toward a higher one, so
	# lifting off the accelerator drops the needle instead of letting it hang.
	# With the clutch engaged the driveline already sets the rate, so this only
	# speeds up the free-revving case.
	if target_rpm < previous_rpm:
		response_rate = lerpf(rpm_fall_response, coupled_rpm_response, speed_coupling)

	var response: float = clampf(response_rate * delta, 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, target_rpm, response)
	engine_rpm = clampf(engine_rpm, 0.0, rev_limit_rpm)

	# Settle a stopped engine at exactly zero instead of approaching it forever.
	if not engine_running and engine_rpm < 1.0:
		engine_rpm = 0.0

	if engine_running:
		_update_stall(delta, speed_coupling)

	_update_governing_rpm(driveline_rpm, engagement)
	_update_over_rev_braking(engagement)

	if not is_equal_approx(previous_rpm, engine_rpm):
		rpm_changed.emit(engine_rpm)


## Only a clutch coupling the engine to a slow driveline can stall it, so a
## free-revving engine at idle is left alone. The grace period stops a single
## frame at the boundary from switching the engine off.
func _update_stall(delta: float, speed_coupling: float) -> void:
	if speed_coupling <= 0.0 or engine_rpm >= stall_rpm:
		_stall_timer = 0.0
		return

	_stall_timer += delta
	if _stall_timer >= stall_duration:
		stall()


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
