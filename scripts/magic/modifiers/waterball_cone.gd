@abstract
extends Modifier

const CONE := preload("res://scenes/projectiles/waterball_profiles/cone.tres")

static var attributes: Dictionary[SpellTypes.Attribute, Callable] = {
	SpellTypes.Attribute.SHAPE: func(_ctx: BranchContext, _value: Variant) -> Resource: return CONE,
	SpellTypes.Attribute.SPAWN_REGION: func(_ctx: BranchContext, _value: Variant) -> int: return SpellTypes.SpawnRegion.CLOSE,
	SpellTypes.Attribute.DAMAGE: func(_ctx: BranchContext, value: Variant) -> int: return int(value) + 5,
}
static var info := Modifier.Info.new({
	SpellTypes.Attribute.SHAPE: Modifier.Composition.EXCLUSIVE,
	SpellTypes.Attribute.SPAWN_REGION: Modifier.Composition.EXCLUSIVE,
})

static func _static_init() -> void:
	attributes.make_read_only()

static func eval(_ctx: BranchContext) -> void:
	pass
