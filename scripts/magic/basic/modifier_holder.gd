class_name ModifierHolder extends RefCounted

var _definition: StaticModifierData
var _eval: Callable
var _attributes: Dictionary[SpellTypes.Attribute, Callable] = {}
var _info: Modifier.Info

var definition: StaticModifierData:
	get: return _definition
var id: int:
	get: return _definition.id
var attributes: Dictionary[SpellTypes.Attribute, Callable]:
	get: return _attributes
var info: Modifier.Info:
	get: return _info

func _init(data: StaticModifierData) -> void:
	assert(data != null && data.implementation != null, "Modifier definition required")
	_definition = data
	_eval = data.implementation.eval
	_attributes = data.implementation.attributes
	_info = data.implementation.info

func eval(ctx: BranchContext) -> void:
	_eval.call(ctx)
