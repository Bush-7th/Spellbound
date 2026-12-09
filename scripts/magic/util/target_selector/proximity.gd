extends TargetSelector

const TARGET_LAYER: int = 2

var _query := PhysicsShapeQueryParameters2D.new()


func _init(radius: float) -> void:
	assert(radius > 0.0, "A proximity query needs a positive radius")
	var shape := CircleShape2D.new()
	shape.radius = radius
	_query.shape = shape
	_query.collision_mask = TARGET_LAYER


func select(ctx: BranchContext) -> Array[Target]:
	var target := select_nearest(ctx.anchor, ctx.cast_ctx.caster)
	var targets: Array[Target] = []
	if target != EmptyTarget.TARGET:
		targets.append(target)
	return targets


func select_nearest(origin: Vector2, caster: PhysicsBody2D) -> Target:
	if not is_instance_valid(caster) or not caster.is_inside_tree():
		return EmptyTarget.TARGET
	_query.exclude = [caster.get_rid()]
	_query.transform.origin = origin
	var nearest: Node2D
	var distance := INF
	for hit in caster.get_world_2d().direct_space_state.intersect_shape(_query, 64):
		var candidate := hit.get("collider") as Node2D
		assert(is_instance_valid(candidate), "Expected a physics body in the target query")
		var candidate_distance := origin.distance_squared_to(candidate.global_position)
		if candidate_distance < distance:
			distance = candidate_distance
			nearest = candidate
	return LiveTarget.new(nearest) if is_instance_valid(nearest) else EmptyTarget.TARGET


class LiveTarget extends Target:
	var _body: Node2D

	func _init(body: Node2D) -> void:
		_body = body

	func get_position() -> Vector2:
		return _body.global_position if is_instance_valid(_body) else Vector2.INF
