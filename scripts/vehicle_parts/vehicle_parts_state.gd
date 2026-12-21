class_name VehiclePartsState
extends Node
## The engine parts of one vehicle: which are fitted and their condition
## (0-100 %). A missing part has no entry. Lives as "PartsState" under the
## vehicle and is the drivetrain's `modifiers` hook (can_start, power and fuel
## factors). Changed only through VehiclePartsService. What worn and missing
## parts do is set in a VehiclePartsEffects resource.

signal changed(slot_id: StringName)
## The engine would not start or cut out. `reason` is for the player; `sound`
## is SOUND_CLICK (starter has no power), SOUND_CRANK (turns, won't fire) or "".
signal start_refused(reason: String, sound: StringName)

const NODE_NAME: StringName = &"PartsState"
const SOUND_CLICK: StringName = &"click"
const SOUND_CRANK: StringName = &"crank"
const DIESEL_IGNITION_PARTS: Array[StringName] = [&"spark_plugs", &"ignition_coils", &"ignition_cable"]
const DIESEL_WEAR_RATE_MULTIPLIER: float = 1.5
const DEFAULT_EFFECTS: VehiclePartsEffects = preload("res://resources/vehicle_parts/missing_effects.tres")

## The engine will not start without these spark-ignition parts (plugs: all).
const NO_START_WITHOUT: Array[StringName] = [&"ignition_coils", &"fuel_injectors", &"ignition_cable"]
const IGNITION: Array[StringName] = [&"spark_plugs", &"ignition_coils", &"ignition_cable"]

const AMBIENT_TEMP: float = 30.0
## Where the thermostat holds a healthy engine.
const NORMAL_TEMP: float = 90.0
## Above this the HUD warns.
const HOT_TEMP: float = 105.0
## Above this power drops.
const OVERHEAT_TEMP: float = 112.0
## At this the engine stalls and will not restart until it cools to RESTART_TEMP.
const CRITICAL_TEMP: float = 128.0
const RESTART_TEMP: float = 100.0
## Physics ticks per misfire roll (0.1 s at 60 Hz).
const MISFIRE_WINDOW_TICKS: int = 6
const DEFAULT_AGING: VehiclePartsAging = preload("res://resources/vehicle_parts/aging.tres")
const DEFAULT_SMOKE: VehiclePartsSmokeSettings = preload("res://resources/vehicle_parts/smoke.tres")

var layout: VehiclePartsLayout
var is_diesel: bool = false
var wear_rate_multiplier: float = 1.0
var effects: VehiclePartsEffects = DEFAULT_EFFECTS
var smoke_settings: VehiclePartsSmokeSettings = DEFAULT_SMOKE
var aging: VehiclePartsAging = DEFAULT_AGING
## Steam from an overheating engine, 0..1. The particles read only this, so a
## server can sync it and every player sees the same steam.
var steam: float = 0.0
## Load-weighted running seconds not yet booked as wear, and the share of them
## spent overheated.
var _wear_seconds: float = 0.0
var _hot_seconds: float = 0.0
var _wear_clock: float = 0.0
var cylinders: int = 4
## False after the engine was pulled: no slots, and the car will not start.
var has_engine: bool = true
## Seed for this vehicle's random effects, so they replay the same everywhere.
var parts_seed: int = 0
## Engine temperature in °C.
var temperature: float = AMBIENT_TEMP
var _slots: Array[VehiclePartSlot] = []
var _conditions: Dictionary = {}
var _overheat_lock: bool = false
var _misfiring: bool = false
## Physics ticks the engine has run; drives the misfire rolls, so the same seed
## and the same running time give the same misfires on every machine.
var _running_ticks: int = 0
var _piston_seconds: float = 0.0
var _stall_reason: String = ""
var _misfire_rng := RandomNumberGenerator.new()


static func of(vehicle: Node) -> VehiclePartsState:
	return vehicle.get_node_or_null(NodePath(String(NODE_NAME))) as VehiclePartsState if vehicle != null else null


## Starts with every slot fitted at full condition. Per-cylinder slots become
## one slot per cylinder.
func setup(
	value: VehiclePartsLayout,
	seed_value: int,
	cylinder_count: int = 0,
	diesel_engine: bool = false
) -> void:
	layout = value
	parts_seed = seed_value
	is_diesel = diesel_engine
	wear_rate_multiplier = DIESEL_WEAR_RATE_MULTIPLIER if is_diesel else 1.0
	cylinders = cylinder_count if cylinder_count > 0 else (layout.default_cylinders if layout != null else 4)
	has_engine = true
	_slots = expand_layout(layout, cylinders, is_diesel)
	_conditions.clear()
	for slot: VehiclePartSlot in _slots:
		_conditions[slot.id] = 100.0


## The slots `layout` makes on an engine with `cylinder_count` cylinders
## (per-cylinder slots become one each; diesels have no ignition parts).
static func expand_layout(value: VehiclePartsLayout, cylinder_count: int, diesel_engine: bool) -> Array[VehiclePartSlot]:
	var out: Array[VehiclePartSlot] = []
	if value == null:
		return out
	for slot: VehiclePartSlot in value.slots:
		if diesel_engine and DIESEL_IGNITION_PARTS.has(slot.id):
			continue
		out.append_array(slot.expand(cylinder_count))
	return out


# --- Whole engine -----------------------------------------------------------------

## Takes the engine out with all its parts: returns their conditions
## ({slot_id: %}, missing parts left out) and leaves the car with no slots.
func remove_engine() -> Dictionary:
	var parts: Dictionary = _conditions.duplicate()
	has_engine = false
	_slots.clear()
	_conditions.clear()
	temperature = AMBIENT_TEMP
	_overheat_lock = false
	_misfiring = false
	clear_smoke()
	changed.emit(&"")
	return parts


## Puts an engine in: its slots (from the cylinder count and fuel) and the
## conditions it carried. Slots without a condition are missing parts.
func install_engine(cylinder_count: int, diesel_engine: bool, parts: Dictionary) -> void:
	is_diesel = diesel_engine
	wear_rate_multiplier = DIESEL_WEAR_RATE_MULTIPLIER if is_diesel else 1.0
	cylinders = maxi(cylinder_count, 1)
	has_engine = true
	_slots = expand_layout(layout, cylinders, is_diesel)
	_conditions.clear()
	for slot: VehiclePartSlot in _slots:
		if parts.has(slot.id):
			_conditions[slot.id] = clampf(float(parts[slot.id]), 0.0, 100.0)
	changed.emit(&"")


func get_slots() -> Array[VehiclePartSlot]:
	return _slots


func get_slot(id: StringName) -> VehiclePartSlot:
	for slot: VehiclePartSlot in _slots:
		if slot.id == id:
			return slot
	return null


## The slots made from layout slot `group` (several for per-cylinder parts).
func slots_in(group: StringName) -> Array[VehiclePartSlot]:
	var out: Array[VehiclePartSlot] = []
	for slot: VehiclePartSlot in _slots:
		if slot.get_group() == group:
			out.append(slot)
	return out


## How many of a group's parts are missing.
func missing_in(group: StringName) -> int:
	var count: int = 0
	for slot: VehiclePartSlot in slots_in(group):
		if not has_part(slot.id):
			count += 1
	return count


func has_part(id: StringName) -> bool:
	return _conditions.has(id)


## Condition in %, or -1 when the part is missing.
func get_condition(id: StringName) -> float:
	return float(_conditions.get(id, -1.0))


func set_condition(id: StringName, condition: float) -> void:
	if get_slot(id) == null:
		return
	_conditions[id] = clampf(condition, 0.0, 100.0)
	changed.emit(id)


## Takes the part out; returns its condition (-1 if there was none).
func take_part(id: StringName) -> float:
	var condition: float = get_condition(id)
	if _conditions.erase(id):
		changed.emit(id)
	return condition


func vehicle() -> Node3D:
	return get_parent() as Node3D


# --- Wear ------------------------------------------------------------------------

## Rolls worn and missing parts from `profile` with `seed_value` (also the new
## parts seed), so the same seed always gives the same car.
func apply_wear(profile: VehiclePartsWear, seed_value: int) -> void:
	if profile == null:
		return
	parts_seed = seed_value
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for slot: VehiclePartSlot in get_slots():
		var missing: float = profile.battery_missing_chance if slot.id == &"battery" else profile.missing_chance
		var roll: float = rng.randf()
		var condition: float = rng.randf_range(profile.min_condition, profile.max_condition)
		if roll < missing:
			take_part(slot.id)
		else:
			set_condition(slot.id, roundf(condition))


## 0 for a part at good condition or better, up to 1 for a dead or missing one.
func wear_of(id: StringName) -> float:
	if not has_part(id):
		return 1.0
	return clampf((effects.good_condition - get_condition(id)) / effects.good_condition, 0.0, 1.0)


## The worst wear among a group's fitted parts (missing ones are not counted).
func fitted_wear(group: StringName) -> float:
	var worst: float = 0.0
	for slot: VehiclePartSlot in slots_in(group):
		if has_part(slot.id):
			worst = maxf(worst, wear_of(slot.id))
	return worst


## Average condition as 0..1, missing parts counting as 0. 1 for a perfect car,
## 0 without an engine.
func overall_condition() -> float:
	if not has_engine:
		return 0.0
	if _slots.is_empty():
		return 1.0
	var total: float = 0.0
	for slot: VehiclePartSlot in _slots:
		total += maxf(get_condition(slot.id), 0.0)
	return total / (100.0 * _slots.size())


## What the parts do to a car's value: 1.0 when perfect, 0.4 with nothing left.
func value_factor() -> float:
	return lerpf(0.4, 1.0, overall_condition())


## Short state for a price sign: "Condition 63% · Battery missing".
func summary() -> String:
	if not has_engine:
		return "No engine"
	var missing: Array[String] = []
	var groups: Array[StringName] = []
	for slot: VehiclePartSlot in _slots:
		if not groups.has(slot.get_group()):
			groups.append(slot.get_group())
	for group: StringName in groups:
		var count: int = missing_in(group)
		if count == 0:
			continue
		var name: String = slots_in(group)[0].item.item_name if slots_in(group)[0].item != null else String(group).capitalize()
		missing.append("%s missing" % name if slots_in(group).size() == 1 else "%d %ss missing" % [count, name])
	var text: String = "Condition %d%%" % roundi(overall_condition() * 100.0)
	if missing.size() > 2:
		return "%s · %d parts missing" % [text, missing.size()]
	for each: String in missing:
		text += " · " + each
	return text


# --- Drivetrain modifiers ----------------------------------------------------

## Why the engine will not start ("" when it will).
func start_problem() -> String:
	if not has_engine:
		return "No engine"
	if not has_part(&"battery"):
		return "Battery missing"
	if get_condition(&"battery") < effects.dead_battery:
		return "Battery dead"
	var plugs: Array[VehiclePartSlot] = slots_in(&"spark_plugs")
	if not plugs.is_empty() and missing_in(&"spark_plugs") == plugs.size():
		return "Spark plugs missing"
	for group: StringName in NO_START_WITHOUT:
		if not slots_in(group).is_empty() and missing_in(group) > 0:
			return "%s missing" % slots_in(group)[0].item.item_name
	if _overheat_lock:
		return "Engine too hot"
	return ""


## The sound a failed start makes for `problem`.
func start_sound(problem: String) -> StringName:
	return SOUND_CLICK if problem.begins_with("Battery") else SOUND_CRANK


func can_start() -> bool:
	var problem: String = start_problem()
	if not problem.is_empty():
		start_refused.emit("Engine won't start: %s" % problem, start_sound(problem))
	return problem.is_empty()


## Engine torque scale: 1.0 with good parts. Worn parts cost a little power,
## missing ones a lot; misfires cut it briefly, heat cuts it hard.
func get_power_factor() -> float:
	var e: VehiclePartsEffects = effects
	var ignition: float = 0.0
	for group: StringName in IGNITION:
		ignition = maxf(ignition, fitted_wear(group))
	var factor: float = lerpf(1.0, 1.0 - e.worn_ignition_power_loss, ignition)
	factor *= maxf(0.0, 1.0 - float(missing_in(&"spark_plugs")) / float(maxi(cylinders, 1)) * e.missing_plug_cylinder_share)
	factor *= lerpf(1.0, 1.0 - e.worn_injector_power_loss, fitted_wear(&"fuel_injectors"))
	if _missing(&"air_filter"):
		factor *= e.missing_air_filter_power
	else:
		factor *= lerpf(1.0, 1.0 - e.worn_air_filter_power_loss, fitted_wear(&"air_filter"))
	if _missing(&"pistons"):
		factor *= e.missing_piston_power
	else:
		factor *= lerpf(1.0, 1.0 - e.worn_piston_power_loss, fitted_wear(&"pistons"))
	if _misfiring:
		factor *= e.misfire_power
	factor *= 1.0 - 0.5 * smoothstep(OVERHEAT_TEMP, CRITICAL_TEMP, temperature)
	return factor


## Fuel burn scale: worn injectors and a clogged or missing air filter burn more.
func get_fuel_factor() -> float:
	var e: VehiclePartsEffects = effects
	var factor: float = 1.0 + e.worn_injector_extra_fuel * fitted_wear(&"fuel_injectors")
	if _missing(&"air_filter"):
		factor *= e.missing_air_filter_fuel
	else:
		factor += e.worn_air_filter_extra_fuel * fitted_wear(&"air_filter")
	return factor


## Misfire chance per 0.1 s of running.
func misfire_chance() -> float:
	var e: VehiclePartsEffects = effects
	var chance: float = 0.0
	for group: StringName in IGNITION:
		chance = maxf(chance, fitted_wear(group) * e.worn_ignition_misfire_chance)
	if missing_in(&"spark_plugs") > 0:
		chance = maxf(chance, e.missing_plug_misfire_chance)
	if _missing(&"pistons"):
		chance = maxf(chance, e.missing_piston_misfire_chance)
	return chance


func is_misfiring() -> bool:
	return _misfiring


func is_overheated() -> bool:
	return _overheat_lock


## Why the running engine has to die now ("" while it may run).
func stall_reason() -> String:
	return _stall_reason


func _missing(group: StringName) -> bool:
	return not slots_in(group).is_empty() and missing_in(group) > 0


# --- Simulation -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var drivetrain := vehicle().get("drivetrain") as Drivetrain if vehicle() != null else null
	if drivetrain == null or drivetrain.engine == null:
		return
	var engine: CarEngine = drivetrain.engine
	var running: bool = drivetrain.is_engine_running()
	if running and not has_engine:
		engine.stall()
	simulate(delta, running, clampf(engine.get_rpm() / maxf(engine.redline_rpm, 1.0), 0.0, 1.0))
	if running and not _stall_reason.is_empty():
		engine.stall()
		start_refused.emit(_stall_reason, &"")
		_stall_reason = ""


## One step of heat, misfires and dying engines; public so tests and a server
## can drive it.
func simulate(delta: float, running: bool, rpm_fraction: float) -> void:
	var e: VehiclePartsEffects = effects
	var cooling_capacity: float
	if _missing(&"radiator"):
		cooling_capacity = e.missing_radiator_cooling
	else:
		cooling_capacity = e.dead_radiator_cooling + (1.0 - e.dead_radiator_cooling) * maxf(get_condition(&"radiator"), 0.0) / 100.0
	if running:
		var heat_scale: float = e.missing_oil_filter_heat if _missing(&"oil_filter") else 1.0 + e.worn_oil_filter_extra_heat * wear_of(&"oil_filter")
		var heat: float = e.heat_rate * (0.35 + 0.65 * rpm_fraction) * heat_scale
		var thermostat: float = smoothstep(NORMAL_TEMP - 6.0, NORMAL_TEMP, temperature)
		var cooling: float = 0.055 * cooling_capacity * maxf(temperature - AMBIENT_TEMP, 0.0) * thermostat
		temperature += (heat - cooling) * delta
		_running_ticks += 1
		_age(delta, rpm_fraction)
		if _running_ticks % MISFIRE_WINDOW_TICKS == 0:
			_misfire_rng.seed = hash([parts_seed, _running_ticks / MISFIRE_WINDOW_TICKS])
			_misfiring = _misfire_rng.randf() < misfire_chance()
		if _missing(&"pistons"):
			_piston_seconds += delta
			if _piston_seconds >= e.missing_piston_stall_seconds:
				_piston_seconds = 0.0
				_stall_reason = "Engine died: Piston missing"
		if temperature >= CRITICAL_TEMP:
			_overheat_lock = true
			_stall_reason = "Engine overheated"
	else:
		temperature -= 0.02 * maxf(temperature - AMBIENT_TEMP, 0.0) * delta
		_misfiring = false
		_piston_seconds = 0.0
		_stall_reason = ""
	if _overheat_lock and temperature <= RESTART_TEMP:
		_overheat_lock = false
	_update_steam(delta)


# --- Wear over time -------------------------------------------------------------

## Collects running time weighted by revs (and heat) and books it as wear every
## aging.tick_seconds.
func _age(delta: float, rpm_fraction: float) -> void:
	var load: float = lerpf(aging.idle_share, 1.0, rpm_fraction) * delta
	_wear_seconds += load
	if temperature > OVERHEAT_TEMP:
		_hot_seconds += load
	_wear_clock += delta
	if _wear_clock >= aging.tick_seconds:
		book_wear()


## Takes the collected wear off every fitted part; public so a server can force it.
func book_wear() -> void:
	for slot: VehiclePartSlot in _slots:
		var hours: float = float(aging.hours_to_zero.get(slot.get_group(), 0.0))
		if hours <= 0.0 or not has_part(slot.id):
			continue
		var heat: float = float(aging.heat_factors.get(slot.get_group(), aging.default_heat_factor))
		var loss: float = (
			100.0 / (hours * 3600.0) * (_wear_seconds + (heat - 1.0) * _hot_seconds)
			* wear_rate_multiplier
		)
		if loss > 0.0:
			set_condition(slot.id, get_condition(slot.id) - loss)
	_wear_seconds = 0.0
	_hot_seconds = 0.0
	_wear_clock = 0.0


# --- Steam ----------------------------------------------------------------------

## Steam the temperature calls for: none below steam_start of the critical
## temperature, dense at it. Only heat steams, whatever the parts.
func steam_target() -> float:
	return smoothstep(smoke_settings.steam_start * CRITICAL_TEMP, CRITICAL_TEMP, temperature)


func clear_smoke() -> void:
	steam = 0.0


## Steam follows the temperature, rising over rise_seconds and fading over
## fade_seconds, so it lingers while a stopped engine cools.
func _update_steam(delta: float) -> void:
	var target: float = steam_target()
	var s: VehiclePartsSmokeSettings = smoke_settings
	steam = minf(steam + delta / s.rise_seconds, target) if steam < target else maxf(steam - delta / s.fade_seconds, target)
