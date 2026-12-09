extends BTAction


func _enter() -> void:
	(agent as EnemyCharacter).start_attack_animation()


func _tick(_delta: float) -> Status:
	var enemy := agent as EnemyCharacter
	enemy.wind_up_attack()
	if get_elapsed_time() < enemy.attack_windup:
		return RUNNING
	enemy.attack_player()
	return SUCCESS
