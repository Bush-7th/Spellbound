class_name ElementarySpellHolder extends RefCounted

var _script: Script
var _info: SpellRegister.SpellInfo

var _eval: Callable
var _attributes: Dictionary[SpellRegister.Attribute, Callable] = {}
var _modifiers: Array[ModifierHolder] = []

var spell_script: Script:
	get: return _script
var info: SpellRegister.SpellInfo:
	get: return _info
var modifiers: Array[ModifierHolder]:
	get: return _modifiers

## Configuration is captured once. SpellBuilder owns compatibility and ordering.
func _init(script: Script, modifiers: Array[ModifierHolder] = []) -> void:
	assert(script != null, "Spell script required")
	_script = script
	_info = script.get(&"info") as SpellRegister.SpellInfo
	_eval = script.eval
	_attributes = script.attributes
	_modifiers = modifiers.duplicate()
	_modifiers.make_read_only()

func supports_attribute(attribute: SpellRegister.Attribute) -> bool:
	return _attributes.has(attribute)

func eval(ctx: BranchContext, allocate_impact: Callable) -> Array[BranchContext]:
	assert(allocate_impact.is_valid(), "Impact allocator required")
	for modifier in _modifiers:
		modifier.eval(ctx)
	var values := _resolve_attributes(ctx)
	var impact: float = allocate_impact.call()
	return _eval.call(ctx, impact, values)

func _resolve_attributes(ctx: BranchContext) -> Dictionary[SpellRegister.Attribute, Variant]:
	var values: Dictionary[SpellRegister.Attribute, Variant] = {}
	for attribute in _attributes:
		values[attribute] = _attributes[attribute].call(ctx, null)
	for modifier in _modifiers:
		for attribute in modifier.attributes:
			values[attribute] = modifier.attributes[attribute].call(ctx, values[attribute])
	values.make_read_only()
	return values
