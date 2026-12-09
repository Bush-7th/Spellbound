extends BTAction


func _tick(_delta: float) -> Status:
	var enemy := agent as EnemyCharacter
	enemy.patrol()
	return RUNNING
