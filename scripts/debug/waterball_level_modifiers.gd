extends RefCounted


@abstract class Count2 extends Modifier:
	static var attributes: Dictionary[SpellRegister.Attribute, Callable] = {
		SpellRegister.Attribute.PROJECTILE_COUNT: func(_ctx: BranchContext, value: Variant) -> Variant: return value * 2,
	}
	static var info := Modifier.Info.new()

	static func eval(_ctx: BranchContext) -> void:
		pass


@abstract class Count3 extends Modifier:
	static var attributes: Dictionary[SpellRegister.Attribute, Callable] = {
		SpellRegister.Attribute.PROJECTILE_COUNT: func(_ctx: BranchContext, value: Variant) -> Variant: return value * 3,
	}
	static var info := Modifier.Info.new()

	static func eval(_ctx: BranchContext) -> void:
		pass


@abstract class Speed2 extends Modifier:
	static var attributes: Dictionary[SpellRegister.Attribute, Callable] = {
		SpellRegister.Attribute.PROJECTILE_SPEED_SCALE: func(_ctx: BranchContext, value: Variant) -> Variant: return value * 2,
	}
	static var info := Modifier.Info.new()

	static func eval(_ctx: BranchContext) -> void:
		pass


@abstract class Speed3 extends Modifier:
	static var attributes: Dictionary[SpellRegister.Attribute, Callable] = {
		SpellRegister.Attribute.PROJECTILE_SPEED_SCALE: func(_ctx: BranchContext, value: Variant) -> Variant: return value * 3,
	}
	static var info := Modifier.Info.new()

	static func eval(_ctx: BranchContext) -> void:
		pass


@abstract class Size2 extends Modifier:
	static var attributes: Dictionary[SpellRegister.Attribute, Callable] = {
		SpellRegister.Attribute.PROJECTILE_SIZE: func(_ctx: BranchContext, value: Variant) -> Variant: return value * 2,
	}
	static var info := Modifier.Info.new()

	static func eval(_ctx: BranchContext) -> void:
		pass


@abstract class Size3 extends Modifier:
	static var attributes: Dictionary[SpellRegister.Attribute, Callable] = {
		SpellRegister.Attribute.PROJECTILE_SIZE: func(_ctx: BranchContext, value: Variant) -> Variant: return value * 3,
	}
	static var info := Modifier.Info.new()

	static func eval(_ctx: BranchContext) -> void:
		pass
