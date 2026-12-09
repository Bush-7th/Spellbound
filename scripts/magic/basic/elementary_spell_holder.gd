class_name ElementarySpellHolder extends RefCounted

var _definition: StaticSpellData

var _eval: Callable
var _attributes: Dictionary[SpellTypes.Attribute, Callable] = {}
var _modifiers: Array[ModifierHolder] = []

var definition: StaticSpellData:
	get: return _definition
var id: int:
	get: return _definition.id
var modifiers: Array[ModifierHolder]:
	get: return _modifiers

## Configuration is captured once. SpellBuilder owns compatibility and ordering.
func _init(data: StaticSpellData, modifiers: Array[ModifierHolder] = []) -> void:
	assert(data != null && data.implementation != null, "Spell definition required")
	_definition = data
	_eval = data.implementation.eval
	_attributes = data.implementation.attributes
	_modifiers = modifiers.duplicate()
	_modifiers.make_read_only()

func supports_attribute(attribute: SpellTypes.Attribute) -> bool:
	return _attributes.has(attribute)

func eval(ctx: BranchContext, allocate_impact: Callable) -> Array[BranchContext]:
	assert(allocate_impact.is_valid(), "Impact allocator required")
	for modifier in _modifiers:
		modifier.eval(ctx)
	var values := _resolve_attributes(ctx)
	var impact: float = allocate_impact.call()
	return _eval.call(ctx, impact, values)

func _resolve_attributes(ctx: BranchContext) -> Dictionary[SpellTypes.Attribute, Variant]:
	var values: Dictionary[SpellTypes.Attribute, Variant] = {}
	for attribute in _attributes:
		values[attribute] = _attributes[attribute].call(ctx, null)
	for modifier in _modifiers:
		for attribute in modifier.attributes:
			values[attribute] = modifier.attributes[attribute].call(ctx, values[attribute])
	values.make_read_only()
	return values
