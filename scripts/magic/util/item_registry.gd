@tool
class_name ItemRegistry extends Resource

const DEFAULT_PATH := "res://assets/item_registry.tres"
enum Kind { SPELL = 1, MODIFIER = 2 }

## Bits 48..63 are reserved, bits 32..47 identify the kind.
static func pack_id(kind: int, local_id: int) -> int:
	assert(kind > 0 && kind <= UINT16_MAX && local_id >= 0 && local_id <= UINT32_MAX)
	return (kind << 32) | local_id

static func kind_of(id: int) -> int:
	return id >> 32 if (id >= 0 && id >> 48 == 0) else 0

static func get_default() -> ItemRegistry:
	return load(DEFAULT_PATH) as ItemRegistry

var _by_id: Dictionary[int, StaticItemData] = {}
var _dirty := true

## Replace a list to change membership. Entries remain editable in the Inspector.
@export var spells: Array[StaticSpellData] = []:
	set(value):
		spells = value.duplicate()
		spells.make_read_only()
		_dirty = true
@export var modifiers: Array[StaticModifierData] = []:
	set(value):
		modifiers = value.duplicate()
		modifiers.make_read_only()
		_dirty = true

func _init() -> void:
	spells.make_read_only()
	modifiers.make_read_only()

func _index() -> Dictionary[int, StaticItemData]:
	if _dirty:
		_by_id.clear()
		for item in spells:
			if item != null:
				_by_id[item.id] = item
		for item in modifiers:
			if item != null:
				_by_id[item.id] = item
		_dirty = false
	return _by_id

func has(id: int) -> bool:
	return _index().has(id)

func get_item(id: int) -> StaticItemData:
	return _index().get(id)

func get_spell(id: int) -> StaticSpellData:
	return get_item(id) as StaticSpellData

func get_modifier(id: int) -> StaticModifierData:
	return get_item(id) as StaticModifierData

func ids_for_type(kind: int) -> PackedInt64Array:
	var ids := PackedInt64Array()
	for id in _index():
		if kind_of(id) == kind:
			ids.append(id)
	ids.sort()
	return ids
