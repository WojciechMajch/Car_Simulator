class_name PlayerInventory
extends RefCounted

signal selection_changed
signal slots_changed
const SLOT_COUNT: int = 5

var selected: int = 0
var slot_count: int:
	get:
		return _items.size()

var _items: Array[ItemDefinition] = []
var _states: Array[Dictionary] = []


func _init(count: int = SLOT_COUNT) -> void:
	_items.resize(maxi(1, count))
	for i in slot_count:
		_states.append({})


func item_at(slot: int) -> ItemDefinition:
	return _items[slot] if _has_slot(slot) else null


func state_at(slot: int) -> Dictionary:
	return _states[slot] if _has_slot(slot) else {}


func put(slot: int, item: ItemDefinition) -> void:
	if not _has_slot(slot):
		return
	_items[slot] = item
	_states[slot] = item.create_state() if item != null else {}
	_notify(slot == selected)


func try_add(item: ItemDefinition) -> bool:
	var slot: int = _items.find(null)
	if slot < 0 or item == null:
		return false
	put(slot, item)
	return true


func move_to_empty(slot: int, target: PlayerInventory) -> bool:
	return target != null and target != self and move_or_swap(slot, target, target._items.find(null))


func move_or_swap(slot: int, target: PlayerInventory, target_slot: int) -> bool:
	var source_item: ItemDefinition = item_at(slot)
	if (source_item == null or target == null or not target._has_slot(target_slot)
			or (target == self and target_slot == slot)):
		return false

	# Publish only after both slots hold their new item and state.
	var source_state: Dictionary = _states[slot]
	_items[slot] = target._items[target_slot]
	_states[slot] = target._states[target_slot]
	target._items[target_slot] = source_item
	target._states[target_slot] = source_state
	if target == self:
		_notify(slot == selected or target_slot == selected)
	else:
		_notify(slot == selected)
		target._notify(target_slot == target.selected)
	return true


func select(slot: int) -> void:
	var next: int = posmod(slot, slot_count)
	if next == selected:
		return
	selected = next
	selection_changed.emit()


func _has_slot(slot: int) -> bool:
	return slot >= 0 and slot < slot_count


func _notify(equipped_changed: bool) -> void:
	if equipped_changed:
		selection_changed.emit()
	slots_changed.emit()
