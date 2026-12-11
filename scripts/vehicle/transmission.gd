class_name Transmission
extends Node
## Gear ratios, final drive, gear selection, gear naming and shift rules.
##
## The gear map is derived from gear_ratios instead of assuming index 0 is
## reverse and 1 is neutral, so an extra ratio in the export becomes a
## selectable, correctly named gear without any other change.
##
## Shift policy lives here because it is a property of the gearbox, with the
## clutch engagement, road speed and redline passed in so this component does
## not depend on Clutch or CarEngine.

const NEUTRAL_NAME: String = "N"
const REVERSE_NAME: String = "R"

## Reverse, neutral, then six forward gears matched to the speeds the car is
## meant to use: the redline arrives at about 45, 75, 115, 155, 195 and
## 229 km/h, with the steps narrowing from 1.67 down to 1.18.
@export var gear_ratios: Array[float] = [-3.2, 0.0, 4.89, 2.93, 1.91, 1.42, 1.13, 0.96]
@export var final_drive: float = 3.9

@export_group("Shifting")
## A shift is accepted only while clutch engagement is at or below this value.
@export var shift_clutch_threshold: float = 0.15
## How long a gear change takes. Torque and force are zero during it.
@export var shift_time: float = 0.25
## Reverse is rejected above this forward speed, and a forward gear is rejected
## above this speed while rolling backwards.
@export var reverse_shift_speed_limit: float = 1.0

signal gear_changed(gear_index: int)

var shift_timer: float = 0.0

var _neutral_index: int = -1
var _reverse_index: int = -1
var _forward_indices: Array[int] = []
var _current_index: int = -1


func _ready() -> void:
	_rebuild_gear_map()
	_current_index = _neutral_index


func _rebuild_gear_map() -> void:
	_neutral_index = -1
	_reverse_index = -1
	_forward_indices.clear()

	for index: int in gear_ratios.size():
		var ratio: float = gear_ratios[index]
		if is_zero_approx(ratio):
			if _neutral_index == -1:
				_neutral_index = index
		elif ratio < 0.0:
			if _reverse_index == -1:
				_reverse_index = index
		else:
			_forward_indices.append(index)

	if _neutral_index == -1:
		push_error("Transmission: gear_ratios has no neutral (0.0) entry.")
	if _forward_indices.is_empty():
		push_error("Transmission: gear_ratios has no forward gear.")


## Replaces the gearbox's settings with an `EngineSpecs` resource and rebuilds the
## gear map from the new ratios. The box lands in neutral: the ratios it held
## before no longer describe the gear it was in.
func apply_specs(specs: EngineSpecs) -> void:
	gear_ratios = specs.gear_ratios.duplicate()
	final_drive = specs.final_drive
	shift_clutch_threshold = specs.shift_clutch_threshold
	shift_time = specs.shift_time
	reverse_shift_speed_limit = specs.reverse_shift_speed_limit

	_rebuild_gear_map()
	_current_index = _neutral_index
	shift_timer = 0.0


func tick(delta: float) -> void:
	shift_timer = maxf(shift_timer - delta, 0.0)


func is_shift_in_progress() -> bool:
	return shift_timer > 0.0


func is_torque_allowed() -> bool:
	return not is_neutral() and not is_shift_in_progress()


func get_gear_index() -> int:
	return _current_index


func get_ratio() -> float:
	if _current_index < 0 or _current_index >= gear_ratios.size():
		return 0.0
	return gear_ratios[_current_index]


func get_driveline_ratio() -> float:
	return get_ratio() * final_drive


func get_lowest_forward_driveline_ratio() -> float:
	if _forward_indices.is_empty():
		return 0.0
	return absf(gear_ratios[_forward_indices[0]]) * final_drive


func is_neutral() -> bool:
	return _current_index == _neutral_index


func is_reverse() -> bool:
	return _current_index == _reverse_index


## True for the first forward gear in the map, which is where idle creep acts.
func is_first_gear() -> bool:
	return not _forward_indices.is_empty() and _current_index == _forward_indices[0]


func get_gear_name() -> String:
	return _get_name_for_index(_current_index)


func select_gear(index: int) -> void:
	var clamped_index: int = clampi(index, 0, gear_ratios.size() - 1)
	if clamped_index == _current_index:
		return

	_current_index = clamped_index
	gear_changed.emit(_current_index)


func select_neutral() -> void:
	shift_timer = 0.0
	select_gear(_neutral_index)


## Asks for the next gear in `direction` (+1 up, -1 down). Returns true when the
## change was accepted. On rejection the current gear is untouched and the rule
## that rejected it is reported with push_warning.
func try_shift(
	direction: int,
	engagement: float,
	forward_speed: float,
	wheel_rpm: float,
	redline_rpm: float
) -> bool:
	if engagement > shift_clutch_threshold:
		push_warning(
			"Shift rejected: clutch engagement %.2f is above the %.2f threshold."
			% [engagement, shift_clutch_threshold]
		)
		return false

	var target_index: int = _current_index + direction
	if target_index < 0 or target_index >= gear_ratios.size():
		push_warning(
			"Shift rejected: no gear %d from index %d." % [direction, _current_index]
		)
		return false

	var target_ratio: float = gear_ratios[target_index]
	var rolling_forward: bool = forward_speed > reverse_shift_speed_limit
	var rolling_backward: bool = forward_speed < -reverse_shift_speed_limit

	if (target_ratio < 0.0 and rolling_forward) or (target_ratio > 0.0 and rolling_backward):
		push_warning(
			"Shift rejected: cannot select %s while rolling at %.2f m/s."
			% [_get_name_for_index(target_index), forward_speed]
		)
		return false

	var target_driveline_rpm: float = absf(target_ratio * final_drive) * wheel_rpm
	if target_driveline_rpm > redline_rpm:
		push_warning(
			"Shift rejected: %s would spin the engine to %.0f RPM, above the %.0f redline."
			% [_get_name_for_index(target_index), target_driveline_rpm, redline_rpm]
		)
		return false

	_current_index = target_index
	shift_timer = shift_time
	gear_changed.emit(_current_index)
	return true


func _get_name_for_index(index: int) -> String:
	if index == _neutral_index:
		return NEUTRAL_NAME
	if index == _reverse_index:
		return REVERSE_NAME

	var forward_position: int = _forward_indices.find(index)
	if forward_position == -1:
		return NEUTRAL_NAME
	return str(forward_position + 1)
