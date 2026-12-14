class_name ItemPickup
extends Area3D

const QUERY_LAYER: int = 1 << 20

@export var item: ItemDefinition
var collected: bool


func collect(inventory: PlayerInventory) -> bool:
	if collected or inventory == null or item == null:
		return false
	collected = true
	if not inventory.try_add(item):
		collected = false
		return false
	hide()
	queue_free()
	return true
