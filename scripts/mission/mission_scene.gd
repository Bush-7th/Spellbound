extends MissionManager

func _ready() -> void:
	var factory := _startup_factory
	_startup_factory = null
	if factory == null:
		factory = ForestMissionFactory.new()
	_begin(factory, $Chunks, $Persistent/PlayerCharacter, $Persistent/GameCamera)
