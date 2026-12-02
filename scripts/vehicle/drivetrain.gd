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

@export var engine: CarEngine
@export var clutch: Clutch
@export var transmission: Transmission

@export_group("Vehicle")
@export var max_engine_force: float = 5400.0
@export var wheel_radius: float = 0.35
@export var max_speed: float = 180.0

@export_group("Engine Braking")
## Below this speed engine braking fades out, so it cannot reverse the car.
@export var engine_braking_epsilon: float = 0.1

var _wheel_force: float = 0.0
var _throttle: float = 0.0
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


func update(
	delta: float,
	accelerate_input: float,
	reverse_input: float,
	clutch_input: float,
	forward_speed: float
) -> void:
	if not _is_configured:
		return

	clutch.update(delta, clutch_input)

	_forward_speed = forward_speed
	_wheel_rpm = (absf(forward_speed) / wheel_radius) * 60.0 / TAU

	transmission.tick(delta)

	# A requested shift is judged against this frame's engagement and road
	# speed, so the decision and the transmitted torque use the same sample.
	if _pending_shift_direction != 0:
		if _try_shift(_pending_shift_direction):
			_rev_matching = true
		_pending_shift_direction = 0

	_throttle = reverse_input if transmission.is_reverse() else accelerate_input

	var driveline_rpm: float = absf(transmission.get_driveline_ratio()) * _wheel_rpm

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

	# Over the redline the drive force is gone and only engine braking is left.
	var brake_torque: float = engine.get_over_rev_braking_torque()
	if brake_torque > 0.0:
		return _over_rev_brake_force(brake_torque)

	if not engine.is_torque_allowed():
		return 0.0

	var reference_ratio: float = transmission.get_lowest_forward_driveline_ratio()
	if is_zero_approx(reference_ratio):
		return 0.0

	# Recomputed from the exports rather than cached, so inspector tuning takes
	# effect immediately.
	var engine_torque_equivalent: float = max_engine_force * wheel_radius / reference_ratio
	var driveline_ratio: float = absf(transmission.get_driveline_ratio())
	var drive_force: float = (
		engine_torque_equivalent
		* _throttle
		* driveline_ratio
		/ wheel_radius
		* clutch.get_engagement()
	)

	return signf(transmission.get_ratio()) * drive_force + _engine_braking_force()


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
	var fade: float = clampf(absf(_forward_speed) / engine_braking_epsilon, 0.0, 1.0)

	return -signf(_forward_speed) * brake_force * fade


## Engine braking opposes travel, not the gear direction, so a car rolling
## backwards in a forward gear is slowed instead of pushed further back.
func _over_rev_brake_force(brake_torque: float) -> float:
	var driveline_ratio: float = absf(transmission.get_driveline_ratio())
	var brake_force: float = brake_torque * driveline_ratio / wheel_radius * clutch.get_engagement()

	return -signf(_forward_speed) * brake_force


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


func toggle_engine() -> void:
	engine.toggle_running()
