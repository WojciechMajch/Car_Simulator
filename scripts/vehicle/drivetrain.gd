class_name Drivetrain
extends Node
## Coordinator for the engine, clutch and transmission.
##
## The vehicle script talks to this node only: it passes raw input in and reads
## engine speed, gear name, force direction and one wheel force out. The chain is
## engine torque -> clutch engagement -> gear ratio * final drive -> wheel force,
## per design D-3. The returned force is already signed along the vehicle's
## forward axis: the gear ratio's sign for drive (so reverse needs no special
## case), the direction of travel for over-rev braking and engine braking.
##
## Two extra terms ride in that same force: stall braking, which stops a stalled
## car quickly, and idle creep, which moves it forward in 1st at closed throttle.

const KMH_PER_MS: float = 3.6
const REVERSE_BRAKE_SPEED: float = 0.5
const THROTTLE_RISE_RATE: float = 8.0

@export var engine: CarEngine
@export var clutch: Clutch
@export var transmission: Transmission

## Optional: something outside the drivetrain that can block starting and scale
## engine power (e.g. worn engine parts). Null = unchanged behaviour.
## Duck-typed: can_start() -> bool, get_power_factor() -> float.
var modifiers: Object = null

@export_group("Vehicle")
@export var max_engine_force: float = 5400.0
@export var wheel_radius: float = 0.35
@export var peak_engine_torque: float = 0.0
@export var max_engine_power_kw: float = 0.0
## Above this road speed the drive force is suppressed. It sits above 6th gear's
## redline speed, so the car is limited by drag rather than by this cap.
@export var max_speed: float = 240.0

@export_group("Acceleration Modes")
## Drive force in light acceleration as a fraction of the hard-mode force. Light
## mode is the gentle one: the car pulls away and builds speed more slowly,
## while the engine's lower RPM ceiling stays reachable in every gear.
@export var light_acceleration_force_scale: float = 0.7

@export_group("Gear Force Compensation")
## Extra force given to the taller gears, as a fraction of 1st gear's force. The
## engine has one flat torque figure, so each gear multiplies it by its own
## ratio and 6th would pull about a fifth as hard as 1st. This blends every
## forward gear's force back toward 1st gear's, so the car still builds speed -
## and sheds revs on a lift-off - in 5th and 6th. 1st gear and reverse are left
## unchanged.
@export var tall_gear_force_boost: float = 0.65

@export_group("Engine Braking")
## Below this speed engine braking fades out, so it cannot reverse the car.
@export var engine_braking_epsilon: float = 0.1

@export_group("Idle Creep")
## Speed idle creep settles at in 1st gear, in km/h. With the throttle closed
## and the clutch released the car pulls away on its own up to about this.
@export var creep_speed: float = 8.0
## Wheel force creep applies at full strength, in N. It fades out over
## creep_fade_band below creep_speed, so the car settles slightly under it.
@export var creep_force: float = 2500.0
## Width of the fade band under creep_speed, in km/h.
@export var creep_fade_band: float = 0.7
## Creep acts only at or below this throttle, so pressing W drives normally.
@export var creep_max_throttle: float = 0.05

@export_group("Stall Braking")
## Force that slows a stalled car in gear, in N. The stalled engine still drags
## on the wheels, so the car stops quickly instead of coasting.
@export var stall_braking_force: float = 12000.0
## Below this speed the stall braking fades out, so it cannot reverse the car.
@export var stall_braking_epsilon: float = 0.5

var _wheel_force: float = 0.0
var _throttle: float = 0.0
var _drive_throttle: float = 0.0
var _forward_speed: float = 0.0
var _wheel_rpm: float = 0.0
var _pending_shift_direction: int = 0
## Set when a shift is accepted; held until the clutch is back in or the
## driveline is too slow to drive the engine (a launch).
var _rev_matching: bool = false
var _is_configured: bool = false


func _ready() -> void:
	_is_configured = engine != null and clutch != null and transmission != null

	if not _is_configured:
		push_error("Drivetrain: engine, clutch and transmission must all be assigned.")


## Replaces the engine, the gearbox and the engine's output with an
## `EngineSpecs` resource. Called by the vehicle controller when the car enters
## the tree, so the same drivetrain scene carries a different engine as data.
## The chassis numbers stay on the body; only what the engine and gearbox produce
## is copied here.
func apply_specs(specs: EngineSpecs) -> void:
	if specs == null:
		return

	if engine != null:
		engine.apply_specs(specs)
	if transmission != null:
		transmission.apply_specs(specs)

	max_engine_force = specs.max_engine_force
	peak_engine_torque = specs.peak_engine_torque
	max_engine_power_kw = specs.max_engine_power_kw
	max_speed = specs.max_speed


func update(
	delta: float,
	accelerate_input: float,
	reverse_input: float,
	clutch_input: float,
	forward_speed: float,
	driven_wheel_angular_speed: float = -1.0,
	rear_drive_only: bool = false
) -> void:
	if not _is_configured:
		return

	clutch.update(delta, clutch_input)

	_forward_speed = forward_speed
	var wheel_speed_rad_s: float = driven_wheel_angular_speed
	if wheel_speed_rad_s < 0.0:
		wheel_speed_rad_s = absf(forward_speed) / wheel_radius
	_wheel_rpm = wheel_speed_rad_s * 60.0 / TAU

	transmission.tick(delta)

	# A requested shift is judged against this frame's engagement and road
	# speed, so the decision and the transmitted torque use the same sample.
	if _pending_shift_direction != 0:
		if _try_shift(_pending_shift_direction):
			_rev_matching = true
		_pending_shift_direction = 0

	_throttle = accelerate_input if rear_drive_only else accelerate_input * (1.0 - reverse_input)
	if transmission.is_reverse():
		_throttle = 0.0
		if forward_speed <= REVERSE_BRAKE_SPEED:
			_throttle = reverse_input * (1.0 - accelerate_input)
	# Ease into positive torque. Lifting off immediately hands control to engine drag.
	_drive_throttle = minf(_throttle, move_toward(_drive_throttle, _throttle, THROTTLE_RISE_RATE * delta))

	var driveline_rpm: float = absf(transmission.get_driveline_ratio()) * _wheel_rpm

	# Idle creep stands in for clutch slip: while the car is slower than the
	# creep speed the clutch lets the engine turn at least at that speed's
	# driveline speed, instead of dragging it below the stall speed.
	if _is_creeping():
		driveline_rpm = maxf(driveline_rpm, _get_creep_driveline_rpm())

	# Hold the rev-match until the clutch is back in, so releasing it does not
	# drop the needle toward idle. Below idle driveline speed (a launch from
	# rest) the engine must be free to rev, so the match ends there.
	if _rev_matching and (
		clutch.get_engagement() >= 1.0 or driveline_rpm <= engine.idle_rpm
	):
		_rev_matching = false

	# In neutral there is no driveline link, so engagement must not pull the
	# engine toward a zero driveline speed - the engine free-revs instead.
	var rpm_engagement: float = 0.0 if transmission.is_neutral() else clutch.get_engagement()
	# A shift rev-matches the gear being selected, so the needle lands on the
	# new ratio's speed instead of free-revving and then catching up.
	var shift_sync: bool = _rev_matching and not transmission.is_neutral()

	engine.update(
		delta, _throttle, driveline_rpm, rpm_engagement, is_torque_allowed(), shift_sync
	)

	_wheel_force = _calculate_wheel_force()


func reset_motion() -> void:
	_pending_shift_direction = 0
	_rev_matching = false
	_drive_throttle = 0.0
	_wheel_force = 0.0
	transmission.select_neutral()


func request_shift(direction: int) -> void:
	_pending_shift_direction = direction


func _try_shift(direction: int) -> bool:
	return transmission.try_shift(
		direction,
		clutch.get_engagement(),
		_forward_speed,
		_wheel_rpm,
		engine.redline_rpm
	)


func is_torque_allowed() -> bool:
	return transmission.is_torque_allowed()


func _calculate_wheel_force() -> float:
	if transmission.is_neutral():
		return 0.0

	# A stalled engine drags on the wheels through the engaged clutch, so the
	# car sheds speed quickly instead of coasting on resistance alone.
	if engine.is_stalled():
		return _stall_brake_force()

	# Over the redline the drive force is gone and only engine braking is left.
	var brake_torque: float = engine.get_over_rev_braking_torque()
	if brake_torque > 0.0:
		return _over_rev_brake_force(brake_torque)

	if not engine.is_running() or not is_torque_allowed():
		return 0.0

	var reference_ratio: float = transmission.get_lowest_forward_driveline_ratio()
	if is_zero_approx(reference_ratio):
		return 0.0

	# Recomputed from the exports rather than cached, so inspector tuning takes
	# effect immediately.
	var peak_torque: float = peak_engine_torque
	if peak_torque <= 0.0:
		peak_torque = max_engine_force * wheel_radius / reference_ratio
	var driveline_ratio: float = absf(transmission.get_driveline_ratio())
	var drive_force: float = 0.0
	if engine.is_torque_allowed():
		var engine_torque: float = peak_torque * engine.get_drive_torque_scale()
		if modifiers != null:
			engine_torque *= modifiers.get_power_factor()
		engine_torque *= _get_tall_gear_force_factor()
		if max_engine_power_kw > 0.0:
			var angular_speed: float = engine.get_rpm() * TAU / 60.0
			engine_torque = minf(engine_torque, max_engine_power_kw * 1000.0 / maxf(angular_speed, 1.0))
		drive_force = (
			engine_torque * _drive_throttle * driveline_ratio / wheel_radius * clutch.get_engagement()
		)

	if engine.is_light_acceleration():
		drive_force *= light_acceleration_force_scale

	return (
		signf(transmission.get_ratio()) * drive_force
		+ _engine_braking_force()
		+ _get_creep_force()
	)


## Closed-throttle drag at the wheels, opposing travel. It scales with engine
## speed, gear ratio and clutch engagement, and fades out near a standstill so
## it cannot push the car backwards. Over-rev braking owns the above-redline
## case, and the caller returns early in neutral and during a shift.
func _engine_braking_force() -> float:
	var closed_throttle: float = 1.0 - clampf(_throttle, 0.0, 1.0)
	if closed_throttle <= 0.0:
		return 0.0

	var drag_torque: float = engine.get_engine_braking_torque() * closed_throttle
	var driveline_ratio: float = absf(transmission.get_driveline_ratio())
	var brake_force: float = (
		drag_torque * driveline_ratio / wheel_radius * clutch.get_engagement()
	)
	brake_force *= _get_tall_gear_force_factor()
	var fade: float = clampf(absf(_forward_speed) / engine_braking_epsilon, 0.0, 1.0)

	return -signf(_forward_speed) * brake_force * fade


## How much extra force the selected forward gear gets for being taller than
## 1st, as a multiplier: 1st returns 1.0 and top gear returns
## 1 + tall_gear_force_boost, scaled by how much shorter its driveline ratio is.
## Reverse is left alone, so backing up is exactly as strong as the gearing says.
func _get_tall_gear_force_factor() -> float:
	if tall_gear_force_boost <= 0.0 or transmission.is_reverse() or transmission.is_neutral():
		return 1.0

	var reference_ratio: float = transmission.get_lowest_forward_driveline_ratio()
	if is_zero_approx(reference_ratio):
		return 1.0

	var ratio_fraction: float = absf(transmission.get_driveline_ratio()) / reference_ratio

	return 1.0 + tall_gear_force_boost * clampf(1.0 - ratio_fraction, 0.0, 1.0)


## Creep acts only in the first forward gear, at closed throttle, with the
## clutch biting and the car below creep_speed. Pressing the throttle, rolling
## in another gear or holding the clutch in all leave it off.
func _is_creeping() -> bool:
	if not engine.is_running() or not transmission.is_first_gear():
		return false
	if _throttle > creep_max_throttle or clutch.get_engagement() <= 0.0:
		return false

	return _forward_speed * KMH_PER_MS < creep_speed


## The engine speed a slipping clutch would let 1st gear turn at creep_speed.
func _get_creep_driveline_rpm() -> float:
	var creep_wheel_rpm: float = (creep_speed / KMH_PER_MS) / wheel_radius * 60.0 / TAU

	return absf(transmission.get_driveline_ratio()) * creep_wheel_rpm


## Forward wheel force that pulls the car up to creep_speed, fading out over
## creep_fade_band so it eases in instead of overshooting.
func _get_creep_force() -> float:
	if not _is_creeping():
		return 0.0

	var deficit_kmh: float = creep_speed - _forward_speed * KMH_PER_MS
	var fade: float = 1.0 if deficit_kmh > 0.0 else 0.0
	if creep_fade_band > 0.0:
		fade = clampf(deficit_kmh / creep_fade_band, 0.0, 1.0)

	return signf(transmission.get_ratio()) * creep_force * clutch.get_engagement() * fade


## Braking force for a stalled car, opposing travel. It scales with clutch
## engagement, so holding the clutch in releases the car, and fades out near a
## standstill so it cannot push it backwards.
func _stall_brake_force() -> float:
	var engagement: float = clutch.get_engagement()
	if engagement <= 0.0:
		return 0.0

	var fade: float = 1.0
	if stall_braking_epsilon > 0.0:
		fade = clampf(absf(_forward_speed) / stall_braking_epsilon, 0.0, 1.0)

	return -signf(_forward_speed) * stall_braking_force * engagement * fade


## Engine braking opposes travel, not the gear direction, so a car rolling
## backwards in a forward gear is slowed instead of pushed further back.
func _over_rev_brake_force(brake_torque: float) -> float:
	var driveline_ratio: float = absf(transmission.get_driveline_ratio())
	var brake_force: float = brake_torque * driveline_ratio / wheel_radius * clutch.get_engagement()

	return -signf(_forward_speed) * brake_force


func is_forward_selected() -> bool:
	return transmission.get_ratio() > 0.0


func is_reverse_selected() -> bool:
	return transmission.is_reverse()


func is_propelling() -> bool:
	return _wheel_force * transmission.get_ratio() > 0.0 and (
		_drive_throttle > 0.0 or _is_creeping()
	) and engine.is_running() and engine.get_over_rev_braking_torque() <= 0.0


func get_wheel_force() -> float:
	return _wheel_force


func get_engine_rpm() -> float:
	return engine.get_rpm()


func get_governing_rpm() -> float:
	return engine.get_governing_rpm()


func get_gear_name() -> String:
	return transmission.get_gear_name()


func is_engine_running() -> bool:
	return engine.is_running()


func is_stalled() -> bool:
	return engine.is_stalled()


func toggle_engine() -> void:
	if not engine.is_running():
		var vehicle_fuel: VehicleFuel = get_parent().get_node_or_null(^"FuelTank") as VehicleFuel
		if vehicle_fuel != null and not vehicle_fuel.has_fuel():
			return
		if modifiers != null and not modifiers.can_start():
			return
	engine.toggle_running()


## Switches the acceleration mode the engine's rev limit follows: light caps engine
## speed at `light_acceleration_rpm`, hard runs to the redline. Idle, creep,
## stalling and engine braking are unaffected.
func toggle_acceleration_mode() -> void:
	engine.set_light_acceleration(not engine.is_light_acceleration())


func is_light_acceleration() -> bool:
	return engine.is_light_acceleration()


func get_rev_limit_rpm() -> float:
	return engine.get_rev_limit_rpm()
