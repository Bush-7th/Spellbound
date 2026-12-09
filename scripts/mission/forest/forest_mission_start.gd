extends Interactable

func _on_triggered() -> void:
	MissionManager.start_mission(ForestMissionFactory.new())
