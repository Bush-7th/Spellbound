class_name PlayerInventory extends Node

signal inventory_changed

const DEFAULT_DATA_PATH := "user://player_data.json"
const REGISTRY: ItemRegistry = preload(ItemRegistry.DEFAULT_PATH)

var _items: Dictionary[int, int] = {}

func get_count(id: int) -> int:
	return _items.get(id, 0)

## Returns a snapshot of all stacks, optionally filtered by item type.
func get_counts(kind: int = 0) -> Dictionary[int, int]:
	if kind == 0:
		return _items.duplicate()
	var counts: Dictionary[int, int] = {}
	for id in _items:
		if ItemRegistry.kind_of(id) == kind:
			counts[id] = _items[id]
	return counts

func add(id: int, amount: int = 1) -> bool:
	if amount <= 0 || !_can_adjust(id, amount):
		return false
	_adjust(id, amount)
	inventory_changed.emit()
	return true

func remove(id: int, amount: int = 1) -> bool:
	if amount <= 0 || !_can_adjust(id, -amount):
		return false
	_adjust(id, -amount)
	inventory_changed.emit()
	return true

func _adjust(id: int, amount: int) -> void:
	var count := get_count(id) + amount
	if count == 0:
		_items.erase(id)
	else:
		_items[id] = count

func _can_adjust(id: int, amount: int) -> bool:
	return REGISTRY.has(id) && amount >= -get_count(id)

func can_adjust_multiple(changes: Dictionary[int, int]) -> bool:
	for id in changes:
		if !_can_adjust(id, changes[id]):
			return false
	return true

func adjust_multiple(changes: Dictionary[int, int]) -> bool:
	if !can_adjust_multiple(changes):
		return false
	for id in changes:
		_adjust(id, changes[id])
	if !changes.is_empty():
		inventory_changed.emit()
	return true
