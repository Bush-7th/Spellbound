@abstract
extends Modifier

const CONE := preload("res://scenes/projectiles/waterball_profiles/cone.tres")

static var attributes: Dictionary[SpellRegister.Attribute, Callable] = {
	SpellRegister.Attribute.SHAPE: func(_ctx: BranchContext, _value: Variant) -> Resource: return CONE,
	SpellRegister.Attribute.SPAWN_REGION: func(_ctx: BranchContext, _value: Variant) -> int: return SpellRegister.SpawnRegion.CLOSE,
}
static var info := Modifier.Info.new({
	SpellRegister.Attribute.SHAPE: Modifier.Composition.EXCLUSIVE,
	SpellRegister.Attribute.SPAWN_REGION: Modifier.Composition.EXCLUSIVE,
})

static func _static_init() -> void:
	attributes.make_read_only()

static func eval(_ctx: BranchContext) -> void:
	pass
