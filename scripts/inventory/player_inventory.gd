class_name PlayerInventory
extends RefCounted

signal selection_changed
const SLOT_COUNT: int = 5

var selected: int = 0
var items: Array[ItemDefinition] = []
var states: Array[Dictionary] = []


func _init() -> void:
	items.resize(SLOT_COUNT)
	for i in SLOT_COUNT:
		states.append({})


func put(slot: int, item: ItemDefinition) -> void:
	items[slot] = item
	states[slot] = item.create_state() if item != null else {}
	if slot == selected:
		selection_changed.emit()


func try_add(item: ItemDefinition) -> bool:
	if item == null:
		return false
	var empty: int = items.find(null)
	if empty < 0:
		return false
	put(empty, item)
	return true


func select(slot: int) -> void:
	var next: int = posmod(slot, SLOT_COUNT)
	if next == selected:
		return
	selected = next
	selection_changed.emit()
