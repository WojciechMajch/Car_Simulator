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


func select(slot: int) -> void:
	var next: int = posmod(slot, SLOT_COUNT)
	if next == selected:
		return
	selected = next
	selection_changed.emit()
