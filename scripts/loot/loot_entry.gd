class_name LootEntry
extends Resource
## One possible find in a LootTable: an item, how likely it is against the
## other entries, and for parts the condition range it turns up in.

@export var item: ItemDefinition
## Relative chance against the table's other entries (higher = more common).
@export_range(0.0, 100.0, 0.1) var weight: float = 1.0
@export_range(1, 99, 1) var min_count: int = 1
@export_range(1, 99, 1) var max_count: int = 1
## Condition range for items that carry one (engine parts), in %.
@export_range(0.0, 100.0, 1.0, "suffix:%") var min_condition: float = 10.0
@export_range(0.0, 100.0, 1.0, "suffix:%") var max_condition: float = 90.0
