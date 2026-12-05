class_name ReachAreaObjective extends MissionObjective

var _target: Area2D
var _is_player: Callable

func watch(target: Area2D, is_player: Callable) -> void:
	assert(_target == null && target != null && is_player.is_valid())
	_target = target
	_is_player = is_player
	_target.body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _is_player.call(body):
		_target.body_entered.disconnect(_on_body_entered)
		completed.emit()
