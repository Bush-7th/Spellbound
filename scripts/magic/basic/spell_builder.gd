class_name SpellBuilder extends RefCounted

const MAX_LAYERS := 3
const MAX_SPELLS_PER_LAYER := 5
const MAX_MODIFIERS_PER_SPELL := 4

var _registry: ItemRegistry
var _spell: Spell
var _layers: Array[Spell.SpellLayer]
var _errors: Array[ValidationError] = []

var layer_count: int:
	get: return _layers.size()
var errors: Array[ValidationError]:
	get: return _errors

func _init(spell: Spell = null, registry: ItemRegistry = null) -> void:
	_registry = registry if registry != null else ItemRegistry.get_default()
	_spell = spell if spell != null else Spell.new()
	_layers = _spell.copy_authored_layers()
	_validate()

func get_spells(layer: int) -> Array[ElementarySpellHolder]:
	var spells := _layers[layer].spells.duplicate()
	spells.make_read_only()
	return spells

func can_add_layer() -> bool:
	return layer_count < MAX_LAYERS

func add_layer() -> bool:
	if !can_add_layer():
		return false
	_layers.append(Spell.SpellLayer.new())
	_validate()
	return true

func can_remove_layer(layer: int) -> bool:
	return layer >= 0 && layer < layer_count

func remove_layer(layer: int) -> Spell.SpellLayer:
	if !can_remove_layer(layer):
		return null
	var removed: Spell.SpellLayer = _layers.pop_at(layer)
	_validate()
	return removed

func can_move_layer(from: int, to: int) -> bool:
	return _can_move_entry(_layers, from, _layers, to, MAX_LAYERS, true)

func move_layer(from: int, to: int) -> bool:
	if !can_move_layer(from, to):
		return false
	_move_entry(_layers, from, _layers, to)
	_validate()
	return true

func can_add_spell(layer: int) -> bool:
	return can_remove_layer(layer) && _layers[layer].spells.size() < MAX_SPELLS_PER_LAYER

func add_spell(layer: int, id: int) -> bool:
	if !can_add_spell(layer):
		return false
	var data := _registry.get_spell(id)
	if data == null:
		return false
	_layers[layer].spells.append(ElementarySpellHolder.new(data))
	_validate()
	return true

func can_remove_spell(layer: int, spell: int) -> bool:
	return can_remove_layer(layer) && spell >= 0 && spell < _layers[layer].spells.size()

func remove_spell(layer: int, spell: int) -> ElementarySpellHolder:
	if !can_remove_spell(layer, spell):
		return null
	var removed: ElementarySpellHolder = _layers[layer].spells.pop_at(spell)
	_validate()
	return removed

func can_replace_spell(layer: int, spell: int) -> bool:
	return can_remove_spell(layer, spell)

func replace_spell(layer: int, spell: int, id: int) -> ElementarySpellHolder:
	if !can_replace_spell(layer, spell):
		return null
	var data := _registry.get_spell(id)
	if data == null:
		return null
	var spells := _layers[layer].spells
	var removed := spells[spell]
	spells[spell] = ElementarySpellHolder.new(data)
	_validate()
	return removed

func can_move_spell(from_layer: int, from: int, to_layer: int, to: int) -> bool:
	return can_remove_layer(from_layer) && can_remove_layer(to_layer) && _can_move_entry(
		_layers[from_layer].spells, from, _layers[to_layer].spells, to, MAX_SPELLS_PER_LAYER, from_layer == to_layer
	)

## Insert the existing holder at the final destination index, shifting other spells.
func move_spell(from_layer: int, from: int, to_layer: int, to: int) -> bool:
	if !can_move_spell(from_layer, from, to_layer, to):
		return false
	_move_entry(_layers[from_layer].spells, from, _layers[to_layer].spells, to)
	_validate()
	return true

func can_swap_spells(first_layer: int, first: int, second_layer: int, second: int) -> bool:
	return can_remove_spell(first_layer, first) && can_remove_spell(second_layer, second)

func swap_spells(first_layer: int, first: int, second_layer: int, second: int) -> bool:
	if !can_swap_spells(first_layer, first, second_layer, second):
		return false
	var first_spells := _layers[first_layer].spells
	var second_spells := _layers[second_layer].spells
	var first_spell := first_spells[first]
	first_spells[first] = second_spells[second]
	second_spells[second] = first_spell
	_validate()
	return true

func can_set_modifiers(layer: int, spell: int, ids: PackedInt64Array) -> bool:
	if !can_remove_spell(layer, spell) || ids.size() > MAX_MODIFIERS_PER_SPELL:
		return false
	for id in ids:
		if _registry.get_modifier(id) == null:
			return false
	return true

func set_modifiers(layer: int, spell: int, ids: PackedInt64Array) -> bool:
	if !can_set_modifiers(layer, spell, ids):
		return false
	var modifiers: Array[ModifierHolder] = []
	for id in ids:
		modifiers.append(ModifierHolder.new(_registry.get_modifier(id)))
	_store_modifiers(layer, spell, modifiers)
	_validate()
	return true

func can_add_modifier(layer: int, spell: int) -> bool:
	return can_remove_spell(layer, spell) && _layers[layer].spells[spell].modifiers.size() < MAX_MODIFIERS_PER_SPELL

func add_modifier(layer: int, spell: int, id: int) -> bool:
	if !can_add_modifier(layer, spell):
		return false
	var data := _registry.get_modifier(id)
	if data == null:
		return false
	var modifiers := _layers[layer].spells[spell].modifiers.duplicate()
	modifiers.append(ModifierHolder.new(data))
	_store_modifiers(layer, spell, modifiers)
	_validate()
	return true

func can_remove_modifier(layer: int, spell: int, index: int) -> bool:
	return can_remove_spell(layer, spell) && index >= 0 && index < _layers[layer].spells[spell].modifiers.size()

func remove_modifier(layer: int, spell: int, index: int) -> ModifierHolder:
	if !can_remove_modifier(layer, spell, index):
		return null
	var modifiers := _layers[layer].spells[spell].modifiers.duplicate()
	var removed: ModifierHolder = modifiers.pop_at(index)
	_store_modifiers(layer, spell, modifiers)
	_validate()
	return removed

func can_replace_modifier(layer: int, spell: int, index: int) -> bool:
	return can_remove_modifier(layer, spell, index)

func replace_modifier(layer: int, spell: int, index: int, id: int) -> void:
	if !can_replace_modifier(layer, spell, index):
		return
	var data := _registry.get_modifier(id)
	if data == null:
		return
	var modifiers := _layers[layer].spells[spell].modifiers.duplicate()
	modifiers[index] = ModifierHolder.new(data)
	_store_modifiers(layer, spell, modifiers)
	_validate()

func can_move_modifier(from_layer: int, from_spell: int, from: int, to_layer: int, to_spell: int, to: int) -> bool:
	return can_remove_spell(from_layer, from_spell) && can_remove_spell(to_layer, to_spell) && _can_move_entry(
		_layers[from_layer].spells[from_spell].modifiers, from,
		_layers[to_layer].spells[to_spell].modifiers, to, MAX_MODIFIERS_PER_SPELL,
		from_layer == to_layer && from_spell == to_spell
	)

func move_modifier(from_layer: int, from_spell: int, from: int, to_layer: int, to_spell: int, to: int) -> bool:
	if !can_move_modifier(from_layer, from_spell, from, to_layer, to_spell, to):
		return false
	var source := _layers[from_layer].spells[from_spell].modifiers.duplicate()
	var same_spell := from_layer == to_layer && from_spell == to_spell
	var destination := source if same_spell else _layers[to_layer].spells[to_spell].modifiers.duplicate()
	_move_entry(source, from, destination, to)
	_store_modifiers(from_layer, from_spell, source)
	if !same_spell:
		_store_modifiers(to_layer, to_spell, destination)
	_validate()
	return true

func _store_modifiers(layer: int, spell: int, modifiers: Array[ModifierHolder]) -> void:
	var spells := _layers[layer].spells
	spells[spell] = ElementarySpellHolder.new(spells[spell].definition, modifiers)

## 'to' is the final index. Moving to the end of another list uses its size.
static func _can_move_entry(source: Array, from: int, destination: Array, to: int, capacity: int, same_list: bool) -> bool:
	var last_index := destination.size() - 1 if same_list else destination.size()
	return from >= 0 && from < source.size() && to >= 0 && to <= last_index && (same_list || destination.size() < capacity)

static func _move_entry(source: Array, from: int, destination: Array, to: int) -> void:
	destination.insert(to, source.pop_at(from))

func _validate() -> void:
	var issues: Array[ValidationError] = []
	if _layers.is_empty() || layer_count > MAX_LAYERS:
		issues.append(ValidationError.new(ValidationError.Kind.LAYER_COUNT))
	for layer in layer_count:
		var spells := _layers[layer].spells
		if spells.is_empty() || spells.size() > MAX_SPELLS_PER_LAYER:
			issues.append(ValidationError.new(ValidationError.Kind.SPELL_COUNT, layer))
		for spell in spells.size():
			_validate_spell(spells[spell], layer, spell, issues)
	issues.make_read_only()
	_errors = issues

static func _validate_spell(holder: ElementarySpellHolder, layer: int, spell: int, issues: Array[ValidationError]) -> void:
	const Kind = ValidationError.Kind
	if holder.modifiers.size() > MAX_MODIFIERS_PER_SPELL:
		issues.append(ValidationError.new(Kind.MODIFIER_COUNT, layer, spell))
	for index in holder.modifiers.size():
		var modifier := holder.modifiers[index]
		for attribute in modifier.attributes:
			if !holder.supports_attribute(attribute):
				issues.append(ValidationError.new(Kind.UNSUPPORTED_ATTRIBUTE, layer, spell, index, attribute))
			var policy: Modifier.Composition = modifier.info.composition.get(attribute, Modifier.Composition.CHAINABLE)
			if policy == Modifier.Composition.CHAINABLE:
				continue
			var conflicts := _conflicting_writers(holder.modifiers, index, attribute, policy)
			if !conflicts.is_empty():
				var kind := Kind.EXCLUSIVE_WRITER if policy == Modifier.Composition.EXCLUSIVE else Kind.FINAL_WRITER
				issues.append(ValidationError.new(kind, layer, spell, index, attribute, conflicts))

static func _conflicting_writers(modifiers: Array[ModifierHolder], index: int, attribute: SpellTypes.Attribute, policy: Modifier.Composition) -> PackedInt32Array:
	var conflicts := PackedInt32Array()
	for other in modifiers.size():
		if other != index && (policy == Modifier.Composition.EXCLUSIVE || other > index) && modifiers[other].attributes.has(attribute):
			conflicts.append(other)
	return conflicts

func can_finalize() -> bool:
	return errors.is_empty()

func finalize() -> Spell:
	if !can_finalize():
		return null
	var ordered: Array[Spell.SpellLayer] = []
	for layer in _layers:
		var result := Spell.SpellLayer.new()
		result.spells = LayerOrder.new().order(layer.spells)
		ordered.append(result)
	_spell._compile(_layers, ordered)
	return _spell

## Indices are zero-based in the current draft. -1 indicates an absent index
## or attribute. Conflicting modifiers are on the same spell, in authored order.
class ValidationError extends RefCounted:
	enum Kind {
		LAYER_COUNT,
		SPELL_COUNT,
		MODIFIER_COUNT,
		UNSUPPORTED_ATTRIBUTE,
		FINAL_WRITER,
		EXCLUSIVE_WRITER,
	}

	var _kind: Kind
	var _layer_index: int
	var _spell_index: int
	var _modifier_index: int
	var _attribute: int
	var _conflicting_modifier_indices: PackedInt32Array

	var kind: Kind:
		get: return _kind
	var layer_index: int:
		get: return _layer_index
	var spell_index: int:
		get: return _spell_index
	## The modifier whose policy was violated or whose attribute is unsupported.
	var modifier_index: int:
		get: return _modifier_index
	var attribute: int:
		get: return _attribute
	var conflicting_modifier_indices: PackedInt32Array:
		get: return _conflicting_modifier_indices.duplicate()

	func _init(error_kind: Kind, layer: int = -1, spell: int = -1, modifier: int = -1, field: int = -1, conflicts: PackedInt32Array = []) -> void:
		_kind = error_kind
		_layer_index = layer
		_spell_index = spell
		_modifier_index = modifier
		_attribute = field
		_conflicting_modifier_indices = conflicts.duplicate()

	func _to_string() -> String:
		var location := "Layer %d, spell %d" % [layer_index + 1, spell_index + 1]
		if modifier_index >= 0:
			location += ", modifier %d (%s)" % [modifier_index + 1, SpellTypes.Attribute.find_key(attribute)]
		match kind:
			Kind.LAYER_COUNT:
				return "A spell requires 1 to %d layers" % MAX_LAYERS
			Kind.SPELL_COUNT:
				return "Layer %d requires 1 to %d spells" % [layer_index + 1, MAX_SPELLS_PER_LAYER]
			Kind.MODIFIER_COUNT:
				return "%s allows at most %d modifiers" % [location, MAX_MODIFIERS_PER_SPELL]
			Kind.UNSUPPORTED_ATTRIBUTE:
				return "%s writes an unsupported attribute" % location
			Kind.FINAL_WRITER:
				return "%s must be the last writer" % location
			Kind.EXCLUSIVE_WRITER:
				return "%s must be the only writer" % location
		return ""

## At five spells there are at most 120 orders. Visit authored indices in
## ascending order so the first maximum also wins every tie.
class LayerOrder:
	var _spells: Array[ElementarySpellHolder]
	var _path: Array[ElementarySpellHolder] = []
	var _best: Array[ElementarySpellHolder] = []
	var _best_score: int

	func order(spells: Array[ElementarySpellHolder]) -> Array[ElementarySpellHolder]:
		_spells = spells
		_best_score = -1
		_search(0, 0, 0)
		return _best

	func _search(used: int, produced: int, score: int) -> void:
		if _path.size() == _spells.size():
			if score > _best_score:
				_best_score = score
				_best = _path.duplicate()
			return
		for index in _spells.size():
			var bit := 1 << index
			if used & bit:
				continue
			var holder := _spells[index]
			var info := holder.definition
			var matches := produced & info.input
			var next_score := score
			for field: int in SpellTypes.Field.values():
				if matches & field:
					next_score += 1
			_path.append(holder)
			_search(used | bit, produced | info.output, next_score)
			_path.pop_back()
