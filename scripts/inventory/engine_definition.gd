class_name EngineDefinition
extends ItemDefinition
## A whole engine as an inventory item. The definition says what kind of engine
## it is (type, model, how it drives and sounds); the item state holds the
## condition of every part on it, so an engine pulled from a car keeps its
## parts and puts them back into the next car:
##   {"parts": {slot_id: condition}, "specs": "res://...tres"}
## A missing part has no entry. "specs" is set when the engine came out of a
## car with its own tuning and wins over `engine_specs`.
## Engines are heavy (carry_speed_factor) and never stack.

const STATE_PARTS := "parts"
const STATE_SPECS := "specs"
## Price of an engine with every part dead or missing, as a share of `buy_price`.
const SCRAP_SHARE: float = 0.3

## "i3", "i4", "i6", "v6" or "v8"; vehicles list the types that fit them.
@export var engine_type: StringName
@export var engine_specs: EngineSpecs
@export var engine_model: PackedScene
## Cylinders of `engine_model` (one spark plug slot each).
@export_range(1, 16) var cylinders: int = 4
## Diesel engines have no ignition parts (see VehiclePartsState).
@export var diesel: bool = false

@export_group("Sound")
@export var engine_audio: PackedScene
@export var acceleration_audio: PackedScene
@export var hard_acceleration_audio: PackedScene


## A new engine: every part fitted at 100 %.
func create_state() -> Dictionary:
	var parts: Dictionary = {}
	for id: StringName in part_ids():
		parts[id] = 100.0
	return {STATE_PARTS: parts}


## The part slots this engine carries, as VehiclePartsState builds them.
func part_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for slot: VehiclePartSlot in VehiclePartsState.expand_layout(
			VehiclePartsService.default_layout_resource(), cylinders, diesel):
		ids.append(slot.id)
	return ids


## Average part condition, 0..1; missing parts count as 0.
func condition(state: Dictionary) -> float:
	var ids: Array[StringName] = part_ids()
	if ids.is_empty():
		return 1.0
	var parts: Dictionary = state.get(STATE_PARTS, {})
	var total: float = 0.0
	for id: StringName in ids:
		total += clampf(float(parts.get(id, 0.0)), 0.0, 100.0)
	return total / (100.0 * ids.size())


func price_factor(state: Dictionary) -> float:
	return lerpf(SCRAP_SHARE, 1.0, condition(state))


## The specs a car takes over when this engine goes in.
func specs_for(state: Dictionary) -> EngineSpecs:
	var path: String = String(state.get(STATE_SPECS, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var stored := load(path) as EngineSpecs
		if stored != null:
			return stored
	return engine_specs


## A used engine: each part around `condition` %, a few missing.
func loot_state(condition_value: float, rng: RandomNumberGenerator) -> Dictionary:
	return used_state(rng, condition_value - 25.0, condition_value + 15.0)


## Random part conditions between `low` and `high` %, about one part in ten missing.
func used_state(rng: RandomNumberGenerator, low: float = 15.0, high: float = 95.0, missing_chance: float = 0.1) -> Dictionary:
	var parts: Dictionary = {}
	for id: StringName in part_ids():
		if rng.randf() < missing_chance:
			continue
		parts[id] = roundf(clampf(rng.randf_range(low, maxf(low, high)), 1.0, 100.0))
	return {STATE_PARTS: parts}
