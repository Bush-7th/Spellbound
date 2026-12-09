extends BTCondition

@export var require_attack_ready := false


func _tick(_delta: float) -> Status:
	var enemy := agent as EnemyCharacter
	var condition_met := enemy.can_attack() if require_attack_ready else enemy.has_chase_target()
	return SUCCESS if condition_met else FAILURE
