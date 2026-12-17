class_name LootTable
extends Resource
## What a search or a pickup spot gives: always some scrap (optional), plus a
## number of rolls with a chance each to pick one weighted entry.

@export var scrap_item: ItemDefinition
@export_range(0, 99, 1) var scrap_min: int = 0
@export_range(0, 99, 1) var scrap_max: int = 0
## Rolls for an entry, each hitting with `entry_chance`.
@export_range(0, 10, 1) var rolls: int = 1
@export_range(0.0, 1.0, 0.01) var entry_chance: float = 1.0
@export var entries: Array[LootEntry] = []


## The finds for one search: [{item, count, state}]. Same rng seed, same loot.
func roll(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if scrap_item != null and scrap_max > 0:
		var count: int = rng.randi_range(scrap_min, maxi(scrap_min, scrap_max))
		if count > 0:
			found.append({"item": scrap_item, "count": count, "state": {}})
	for each in rolls:
		if rng.randf() >= entry_chance:
			continue
		var entry: LootEntry = pick(rng)
		if entry == null or entry.item == null:
			continue
		var condition: float = roundf(rng.randf_range(entry.min_condition, maxf(entry.min_condition, entry.max_condition)))
		found.append({
			"item": entry.item,
			"count": rng.randi_range(entry.min_count, maxi(entry.min_count, entry.max_count)),
			# Stackable finds carry no state; parts keep their condition.
			"state": {"condition": condition} if entry.item.max_stack == 1 else {},
		})
	return found


## One entry, weighted.
func pick(rng: RandomNumberGenerator) -> LootEntry:
	var total: float = 0.0
	for entry: LootEntry in entries:
		total += entry.weight
	var at: float = rng.randf() * total
	for entry: LootEntry in entries:
		at -= entry.weight
		if at < 0.0:
			return entry
	return entries.back() if not entries.is_empty() else null
