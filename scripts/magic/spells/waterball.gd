@abstract
extends RefCounted

const Profile := preload("res://scripts/magic/entities/waterball_profile.gd")
const BALL := preload("res://scenes/projectiles/waterball_profiles/ball.tres")
const ProximitySelector := preload("res://scripts/magic/util/target_selector/proximity.gd")

const _waterball_scene := preload("res://scenes/projectiles/waterball.tscn")

static var _attributes: Dictionary[SpellRegister.Attribute, Callable] = {
	SpellRegister.Attribute.FORCE_SCALE: _default_force_scale,
	SpellRegister.Attribute.SHAPE: func(_ctx: BranchContext, _value: Variant) -> Resource: return BALL,
	SpellRegister.Attribute.PROJECTILE_SIZE: func(_ctx: BranchContext, _value: Variant) -> float: return 10.0,
	SpellRegister.Attribute.PROJECTILE_COUNT: func(_ctx: BranchContext, _value: Variant) -> int: return 3,
	SpellRegister.Attribute.PROJECTILE_SPEED_SCALE: func(_ctx: BranchContext, _value: Variant) -> float: return 1.0,
	SpellRegister.Attribute.SPAWN_REGION: func(_ctx: BranchContext, _value: Variant) -> int: return SpellRegister.SpawnRegion.STANDARD,
}
static var attributes: Dictionary[SpellRegister.Attribute, Callable]:
	get: return _attributes

static func _static_init() -> void:
	_attributes.make_read_only()

static func _default_force_scale(_ctx: BranchContext, _current_value: Variant) -> float:
	return 200.0

static func eval(ctx: BranchContext, _impact: float, values: Dictionary[SpellRegister.Attribute, Variant]) -> Array[BranchContext]:
	var caster := ctx.cast_ctx.caster
	assert(is_instance_valid(caster) and caster.is_inside_tree(), "Waterball needs an active caster")
	assert(caster.has_method("get_free_space_region"), "Caster must provide a free-space region")
	var profile := values[SpellRegister.Attribute.SHAPE] as Profile
	assert(profile != null and profile.count_divisor > 0, "Expected a valid Waterball profile")
	# Resolve shape-specific factors separately from modifier composition.
	var count := clampi(ceili(float(values[SpellRegister.Attribute.PROJECTILE_COUNT]) / profile.count_divisor), 0, 12)
	if count == 0:
		return []
	var size := clampf(float(values[SpellRegister.Attribute.PROJECTILE_SIZE]) * profile.size_factor, 4.0, 48.0)
	var speed := clampf(float(values[SpellRegister.Attribute.PROJECTILE_SPEED_SCALE]), 0.1, 3.0)
	var clearance := size * profile.clearance
	var direction := ctx.impulse.normalized()
	if direction.is_zero_approx():
		direction = Vector2.RIGHT

	var selector := FreeSpaceSelector.new()
	selector.region = caster.call("get_free_space_region", values[SpellRegister.Attribute.SPAWN_REGION], ctx.anchor, direction, clearance, count)
	var query_shape := CircleShape2D.new()
	query_shape.radius = clearance
	selector.selector_shape = query_shape
	var positions := selector.select_multiple(caster.get_world_2d().direct_space_state, count)

	var parent_node := caster.get_node(^"%LiquidCanvas")
	var target_region := caster.get_node_or_null(^"TargetSelectorShape/Shape") as CollisionShape2D
	var targets: Array[Target] = []
	var target_selector: TargetSelector
	if profile.target_radius > 0.0:
		target_selector = ProximitySelector.new(profile.target_radius)
	else:
		targets = ctx.get_targets(NearestTargetSelector.new(target_region))

	var waterballs: Array[WaterBall] = []
	for position in positions:
		var waterball: WaterBall = _waterball_scene.instantiate()
		waterball.profile = profile
		waterball.projectile_size = size
		waterball.speed_scale = speed
		waterball.force_scale = values[SpellRegister.Attribute.FORCE_SCALE]
		if target_selector != null:
			var selection_context := ctx.duplicate()
			selection_context.anchor = position
			var selected := target_selector.select(selection_context)
			waterball.target = selected.front() if not selected.is_empty() else EmptyTarget.TARGET
			waterball.collision_mask |= ProximitySelector.TARGET_LAYER
			waterball.lock_rotation = true
			waterball.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
		else:
			waterball.target = targets.pick_random() if not targets.is_empty() else FixedTarget.new(ctx.anchor + ctx.impulse * 100)
		parent_node.add_child(waterball)
		if target_selector != null:
			waterball.add_collision_exception_with(caster)
		waterball.global_position = position
		waterball.global_rotation = direction.angle()
		waterball.reset_physics_interpolation()
		waterballs.append(waterball)

	var overrides := BranchOverrides.new()
	overrides.subjects_override = func(ball: WaterBall) -> Array: return [ball]
	overrides.completion_override = func(ball: WaterBall) -> EvaluationStatus: return ball.completion_status
	var children := ctx.branch(waterballs, overrides)
	# All children have their completion handles before effects can start.
	for waterball in waterballs:
		waterball.eval()
	return children

static var _info := SpellRegister.SpellInfo.new(
	SpellRegister.MagicSchool.ELEMENTAL,
	SpellRegister.Field.ANCHOR | SpellRegister.Field.IMPULSE | SpellRegister.Field.TARGETS,
	SpellRegister.Field.SUBJECTS,
)
static var info: SpellRegister.SpellInfo:
	get: return _info
