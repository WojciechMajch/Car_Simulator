class_name ItemDefinition
extends Resource

@export var item_name: String
@export var icon: Texture2D
@export var view_scene: PackedScene
## How many fit in one inventory slot. Above 1 the item stacks; stackable items
## must not keep per-item state.
@export_range(1, 999, 1) var max_stack: int = 1

@export_group("Trading")
## What the junkyard charges for this item. 0 means it is not sold there.
@export_range(0, 100000, 1, "or_greater", "suffix:$") var buy_price: int = 0
## What the junkyard pays for this item. 0 means it cannot be sold.
@export_range(0, 100000, 1, "or_greater", "suffix:$") var sell_price: int = 0
## Scrap is priced by each junkyard's scrap multiplier.
@export var is_scrap: bool = false

@export_group("Carrying")
## Walking speed while this item is in the player's inventory (1 = no effect).
## Heavy items such as whole engines slow the carrier down.
@export_range(0.2, 1.0, 0.05) var carry_speed_factor: float = 1.0


func create_state() -> Dictionary:
	return {}


## Scales the buy and sell price for one item by its state (1 = list price).
func price_factor(_state: Dictionary) -> float:
	return 1.0


## Item state for a find in condition `condition` (%). Single items keep their
## condition; stackable ones carry no state.
func loot_state(condition: float, _rng: RandomNumberGenerator) -> Dictionary:
	return {"condition": condition} if max_stack == 1 else {}


func equip(
	_state: Dictionary, _model: Node3D, _camera: PlayerCamera, _audio: AudioStreamPlayer
) -> EquippedItem:
	return EquippedItem.new()
