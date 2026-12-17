class_name PlayerInventory
extends RefCounted
## Slots holding an item, its state and a count. Items with `max_stack` > 1
## stack: adding fills existing stacks first, moving onto the same item merges.
## Stackable items carry no per-item state (a merged stack keeps the target's).

signal selection_changed
signal slots_changed
const SLOT_COUNT: int = 5

var selected: int = 0
var slot_count: int:
	get:
		return _items.size()

var _items: Array[ItemDefinition] = []
var _states: Array[Dictionary] = []
var _counts: PackedInt32Array = PackedInt32Array()


func _init(count: int = SLOT_COUNT) -> void:
	_items.resize(maxi(1, count))
	_counts.resize(slot_count)
	for i in slot_count:
		_states.append({})


func item_at(slot: int) -> ItemDefinition:
	return _items[slot] if _has_slot(slot) else null


func state_at(slot: int) -> Dictionary:
	return _states[slot] if _has_slot(slot) else {}


## How many items the slot holds (0 when empty).
func count_at(slot: int) -> int:
	return _counts[slot] if _has_slot(slot) and _items[slot] != null else 0


## Puts `count` of `item` into the slot (clamped to its stack size), replacing
## what was there. A null item or a count below 1 empties the slot.
func put(slot: int, item: ItemDefinition, count: int = 1) -> void:
	if not _has_slot(slot):
		return
	if count < 1:
		item = null
	_items[slot] = item
	_states[slot] = item.create_state() if item != null else {}
	_counts[slot] = clampi(count, 1, _stack_size(item)) if item != null else 0
	_notify(slot == selected)


## How many more of `item` fit, in existing stacks and empty slots.
func space_for(item: ItemDefinition) -> int:
	if item == null:
		return 0
	var room: int = 0
	var size: int = _stack_size(item)
	for slot in slot_count:
		if _items[slot] == null:
			room += size
		elif _items[slot] == item:
			room += size - _counts[slot]
	return room


## Adds `count` of `item`, all or nothing: existing stacks first, then empty slots.
## `state` (for items that do not stack, e.g. a used part's condition) replaces
## the item's fresh state in the new slot.
func try_add(item: ItemDefinition, count: int = 1, state: Dictionary = {}) -> bool:
	if item == null or count < 1 or space_for(item) < count:
		return false
	var left: int = count
	var size: int = _stack_size(item)
	var equipped_changed: bool = false
	for slot in slot_count:
		if left > 0 and _items[slot] == item and _counts[slot] < size:
			var moved: int = mini(left, size - _counts[slot])
			_counts[slot] += moved
			left -= moved
	for slot in slot_count:
		if left > 0 and _items[slot] == null:
			var moved: int = mini(left, size)
			_items[slot] = item
			_states[slot] = state.duplicate(true) if not state.is_empty() and size == 1 else item.create_state()
			_counts[slot] = moved
			left -= moved
			equipped_changed = equipped_changed or slot == selected
	_notify(equipped_changed)
	return true


## Takes up to `count` from the slot; returns how many were taken.
func remove(slot: int, count: int = 1) -> int:
	var held: int = count_at(slot)
	var taken: int = clampi(count, 0, held)
	if taken == 0:
		return 0
	_counts[slot] -= taken
	if _counts[slot] == 0:
		_items[slot] = null
		_states[slot] = {}
		_notify(slot == selected)
	else:
		_notify(false)
	return taken


## Total count of `item` over all slots.
func count_of(item: ItemDefinition) -> int:
	var total: int = 0
	for slot in slot_count:
		if _items[slot] == item and item != null:
			total += _counts[slot]
	return total


## Moves the whole slot into `target`: onto matching stacks first, the rest
## into an empty slot. False when nothing could move.
func move_to_empty(slot: int, target: PlayerInventory) -> bool:
	if target == null or target == self or item_at(slot) == null:
		return false
	var item: ItemDefinition = _items[slot]
	if _stack_size(item) > 1:
		var moved_any: bool = false
		for target_slot in target.slot_count:
			if target._items[target_slot] == item and count_at(slot) > 0:
				moved_any = move_amount(slot, target, target_slot, count_at(slot)) or moved_any
		if count_at(slot) == 0:
			return true
		var empty: int = target._items.find(null)
		return move_or_swap(slot, target, empty) if empty >= 0 else moved_any
	return move_or_swap(slot, target, target._items.find(null))


## Moves the slot onto `target_slot`: merges into the same stackable item,
## otherwise swaps the two slots.
func move_or_swap(slot: int, target: PlayerInventory, target_slot: int) -> bool:
	var source_item: ItemDefinition = item_at(slot)
	if (source_item == null or target == null or not target._has_slot(target_slot)
			or (target == self and target_slot == slot)):
		return false
	if target._items[target_slot] == source_item and _stack_size(source_item) > 1:
		return move_amount(slot, target, target_slot, count_at(slot))

	# Publish only after both slots hold their new item and state.
	var source_state: Dictionary = _states[slot]
	var source_count: int = _counts[slot]
	_items[slot] = target._items[target_slot]
	_states[slot] = target._states[target_slot]
	_counts[slot] = target._counts[target_slot]
	target._items[target_slot] = source_item
	target._states[target_slot] = source_state
	target._counts[target_slot] = source_count
	if target == self:
		_notify(slot == selected or target_slot == selected)
	else:
		_notify(slot == selected)
		target._notify(target_slot == target.selected)
	return true


## Moves `amount` from the slot to `target_slot`, which must be empty or hold
## the same stackable item; only what fits moves. Splits or merges stacks.
func move_amount(slot: int, target: PlayerInventory, target_slot: int, amount: int) -> bool:
	var item: ItemDefinition = item_at(slot)
	if (item == null or target == null or not target._has_slot(target_slot)
			or (target == self and target_slot == slot) or amount < 1):
		return false
	var there: ItemDefinition = target._items[target_slot]
	if there != null and (there != item or _stack_size(item) < 2):
		return false
	var moving: int = mini(mini(amount, count_at(slot)), _stack_size(item) - target.count_at(target_slot))
	if moving < 1:
		return false
	if moving == count_at(slot) and there == null:
		return move_or_swap(slot, target, target_slot)
	if there == null:
		target._items[target_slot] = item
		target._states[target_slot] = item.create_state()
		target._counts[target_slot] = 0
	target._counts[target_slot] += moving
	_counts[slot] -= moving
	var emptied: bool = _counts[slot] == 0
	if emptied:
		_items[slot] = null
		_states[slot] = {}
	if target == self:
		_notify((emptied and slot == selected) or (there == null and target_slot == selected))
	else:
		_notify(emptied and slot == selected)
		target._notify(there == null and target_slot == target.selected)
	return true


func select(slot: int) -> void:
	var next: int = posmod(slot, slot_count)
	if next == selected:
		return
	selected = next
	selection_changed.emit()


func _stack_size(item: ItemDefinition) -> int:
	return maxi(1, item.max_stack) if item != null else 1


func _has_slot(slot: int) -> bool:
	return slot >= 0 and slot < slot_count


func _notify(equipped_changed: bool) -> void:
	if equipped_changed:
		selection_changed.emit()
	slots_changed.emit()
