class_name NearestTargetSelector extends TargetSelector

var query_shape := CapsuleShape2D.new()
var query := PhysicsShapeQueryParameters2D.new()
var preset: CollisionShape2D
 
func _init(shape_preset: CollisionShape2D = null) -> void:
	preset = shape_preset
	query.collision_mask = 2

func select(ctx: BranchContext) -> Array[Target]:
	var caster := ctx.cast_ctx.caster
	if !is_instance_valid(caster) || !caster.is_inside_tree():
		return []
	if is_instance_valid(preset):
		assert(preset.shape != null, "Target-selection preset must have a shape")
		query.shape = preset.shape
		query.transform = preset.global_transform
	else:
		if ctx.impulse.is_zero_approx():
			return []
		query_shape.radius = 0.6 * ctx.impulse.length()
		query_shape.height = 2.0 * ctx.impulse.length()
		query.shape = query_shape
		query.transform = Transform2D(ctx.impulse.angle() + PI / 2.0, ctx.anchor + ctx.impulse)

	query.exclude = [caster.get_rid()]
	
	var intersections := caster.get_world_2d().direct_space_state.intersect_shape(query)

	var targets: Array[Target] = Array(intersections.map(
		func(dict: Dictionary):
			return FixedTarget.new((PhysicsServer2D.body_get_state(
				dict['rid'],
				PhysicsServer2D.BODY_STATE_TRANSFORM
			) as Transform2D).origin)
	), TYPE_OBJECT, &'RefCounted', preload("res://scripts/magic/basic/target.gd"))
	return targets
