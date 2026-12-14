class_name PlayerInventory
extends RefCounted

signal selection_changed
const SLOT_COUNT: int = 5

var selected: int = 0
var slot_count: int = SLOT_COUNT
var items: Array[ItemDefinition] = []
var states: Array[Dictionary] = []


func _init(count: int = SLOT_COUNT) -> void:
	slot_count = maxi(1, count)
	items.resize(slot_count)
	for i in slot_count:
		states.append({})


func put(slot: int, item: ItemDefinition) -> void:
	put_with_state(slot, item, item.create_state() if item != null else {})


func put_with_state(slot: int, item: ItemDefinition, state: Dictionary) -> void:
	items[slot] = item
	states[slot] = state.duplicate(true) if item != null else {}
	if slot == selected:
		selection_changed.emit()


func select(slot: int) -> void:
	var next: int = posmod(slot, slot_count)
	if next == selected:
		return
	selected = next
	selection_changed.emit()
