extends MissionManager

const CAMP_SCENE := "res://scenes/camp.tscn"

func _ready() -> void:
	var factory := _startup_factory
	_startup_factory = null
	if factory == null:
		factory = ForestMissionFactory.new()
	_begin(factory, $Chunks, $Persistent/PlayerCharacter, $Persistent/GameCamera)
	if factory is ForestMissionFactory:
		_mission.current_objective_updated.connect(_return_to_camp_if_complete, CONNECT_DEFERRED)

func _return_to_camp_if_complete() -> void:
	if _mission == null || _mission.current_objective != null || get_tree().current_scene != self:
		return
	var result := get_tree().change_scene_to_file(CAMP_SCENE)
	if result != OK:
		push_error("Could not return to Camp: %s" % error_string(result))
