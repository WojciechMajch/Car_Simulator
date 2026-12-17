class_name VehiclePartsState
extends Node
## The engine parts of one vehicle: which are fitted and their condition
## (0-100 %). A missing part has no entry. Lives as "PartsState" under the
## vehicle and is the drivetrain's `modifiers` hook (can_start, power and fuel
## factors). Changed only through VehiclePartsService.

signal changed(slot_id: StringName)
## The engine would not start, or stalled from heat; `reason` is for the player.
signal start_refused(reason: String)

const NODE_NAME: StringName = &"PartsState"
## At or above this a part works like new.
const GOOD_CONDITION: float = 70.0
## Below this the battery cannot turn the engine over.
const DEAD_BATTERY: float = 10.0
## Without these the engine cannot run at all.
const ESSENTIAL: Array[StringName] = [&"spark_plugs", &"ignition_coils", &"ignition_cable", &"fuel_injectors", &"pistons"]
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

var layout: VehiclePartsLayout
## Seed for this vehicle's random effects, so they replay the same everywhere.
var parts_seed: int = 0
var _conditions: Dictionary = {}
## Engine temperature in °C.
var temperature: float = AMBIENT_TEMP
var _overheat_lock: bool = false
var _misfiring: bool = false
## Physics ticks the engine has run; drives the misfire rolls, so the same seed
## and the same running time give the same misfires on every machine.
var _running_ticks: int = 0
var _misfire_rng := RandomNumberGenerator.new()


static func of(vehicle: Node) -> VehiclePartsState:
	return vehicle.get_node_or_null(NodePath(String(NODE_NAME))) as VehiclePartsState if vehicle != null else null


## Starts with every slot fitted at full condition.
func setup(value: VehiclePartsLayout, seed_value: int) -> void:
	layout = value
	parts_seed = seed_value
	_conditions.clear()
	for slot: VehiclePartSlot in layout.slots:
		_conditions[slot.id] = 100.0


func get_slots() -> Array[VehiclePartSlot]:
	return layout.slots if layout != null else ([] as Array[VehiclePartSlot])


func get_slot(id: StringName) -> VehiclePartSlot:
	return layout.get_slot(id) if layout != null else null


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


## 0 for a part at GOOD_CONDITION or better, up to 1 for a dead or missing one.
func wear_of(id: StringName) -> float:
	if not has_part(id):
		return 1.0
	return clampf((GOOD_CONDITION - get_condition(id)) / GOOD_CONDITION, 0.0, 1.0)


## Average condition as 0..1, missing parts counting as 0. 1 for a perfect car.
func overall_condition() -> float:
	var slots: Array[VehiclePartSlot] = get_slots()
	if slots.is_empty():
		return 1.0
	var total: float = 0.0
	for slot: VehiclePartSlot in slots:
		total += maxf(get_condition(slot.id), 0.0)
	return total / (100.0 * slots.size())


## What the parts do to a car's resale value: 1.0 when perfect, 0.4 with nothing left.
func value_factor() -> float:
	return lerpf(0.4, 1.0, overall_condition())


# --- Drivetrain modifiers ----------------------------------------------------

## Why the engine will not start ("" when it will).
func start_problem() -> String:
	if not has_part(&"battery"):
		return "no battery"
	if get_condition(&"battery") < DEAD_BATTERY:
		return "the battery is dead"
	for id: StringName in ESSENTIAL:
		if not has_part(id):
			return "no %s" % get_slot(id).get_display_name().to_lower()
	if _overheat_lock:
		return "the engine is too hot"
	return ""


func can_start() -> bool:
	var problem: String = start_problem()
	if not problem.is_empty():
		start_refused.emit("Engine won't start: %s" % problem)
	return problem.is_empty()


## Engine torque scale: 1.0 with good parts; worn ignition, injectors, air
## filter or pistons cost power, misfires cut it briefly, heat cuts it hard.
func get_power_factor() -> float:
	var ignition: float = 0.0
	for id: StringName in IGNITION:
		ignition = maxf(ignition, wear_of(id))
	var factor: float = lerpf(1.0, 0.7, ignition)
	factor *= lerpf(1.0, 0.75, wear_of(&"fuel_injectors"))
	factor *= lerpf(1.0, 0.85, wear_of(&"air_filter"))
	factor *= lerpf(1.0, 0.6, wear_of(&"pistons"))
	if _misfiring:
		factor *= 0.25
	factor *= 1.0 - 0.5 * smoothstep(OVERHEAT_TEMP, CRITICAL_TEMP, temperature)
	return factor


## Fuel burn scale: worn injectors and a clogged or missing air filter burn more.
func get_fuel_factor() -> float:
	return 1.0 + 0.5 * wear_of(&"fuel_injectors") + 0.25 * wear_of(&"air_filter")


func is_misfiring() -> bool:
	return _misfiring


func is_overheated() -> bool:
	return _overheat_lock


# --- Simulation -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var drivetrain := vehicle().get("drivetrain") as Drivetrain if vehicle() != null else null
	if drivetrain == null or drivetrain.engine == null:
		return
	var engine: CarEngine = drivetrain.engine
	var running: bool = drivetrain.is_engine_running()
	simulate(delta, running, clampf(engine.get_rpm() / maxf(engine.redline_rpm, 1.0), 0.0, 1.0))
	if running and temperature >= CRITICAL_TEMP:
		_overheat_lock = true
		engine.stall()
		start_refused.emit("Engine overheated")


## One step of heat and misfires; public so tests and a server can drive it.
func simulate(delta: float, running: bool, rpm_fraction: float) -> void:
	var cooling_capacity: float = 0.12 + 0.88 * maxf(get_condition(&"radiator"), 0.0) / 100.0
	if running:
		var heat: float = 3.0 * (0.35 + 0.65 * rpm_fraction) * (1.0 + 0.4 * wear_of(&"oil_filter"))
		var thermostat: float = smoothstep(NORMAL_TEMP - 6.0, NORMAL_TEMP, temperature)
		var cooling: float = 0.055 * cooling_capacity * maxf(temperature - AMBIENT_TEMP, 0.0) * thermostat
		temperature += (heat - cooling) * delta
		_running_ticks += 1
		if _running_ticks % MISFIRE_WINDOW_TICKS == 0:
			_roll_misfire()
	else:
		temperature -= 0.02 * maxf(temperature - AMBIENT_TEMP, 0.0) * delta
		_misfiring = false
	if _overheat_lock and temperature <= RESTART_TEMP:
		_overheat_lock = false


func _roll_misfire() -> void:
	var ignition: float = 0.0
	for id: StringName in IGNITION:
		ignition = maxf(ignition, wear_of(id))
	_misfire_rng.seed = hash([parts_seed, _running_ticks / MISFIRE_WINDOW_TICKS])
	_misfiring = _misfire_rng.randf() < ignition * 0.45
