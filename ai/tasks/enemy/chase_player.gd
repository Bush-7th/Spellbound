extends BTAction

const MIN_FORWARD_PROGRESS := 2.0

var _progress_x: float
var _direction: float
var _stuck_for: float


func _enter() -> void:
	_reset_progress(agent as EnemyCharacter)


func _tick(delta: float) -> Status:
	var enemy := agent as EnemyCharacter
	var wants_to_advance := enemy.chase_player()
	var forward_progress := (enemy.global_position.x - _progress_x) * enemy.facing_direction
	if not wants_to_advance or not enemy.is_on_floor():
		_reset_progress(enemy)
	elif _direction != enemy.facing_direction or forward_progress >= MIN_FORWARD_PROGRESS:
		_reset_progress(enemy)
	else:
		_stuck_for += delta
		if _stuck_for >= enemy.chase_stuck_time:
			enemy.try_chase_jump()
			_reset_progress(enemy)
	return RUNNING


func _reset_progress(enemy: EnemyCharacter) -> void:
	_progress_x = enemy.global_position.x
	_direction = enemy.facing_direction
	_stuck_for = 0.0
