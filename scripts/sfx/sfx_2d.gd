class_name Sfx2D
extends RefCounted

static var sfx_data: SfxData = preload("res://assets/sfx/world_sfx_data.tres")

static func get_stream(sfx_name: StringName) -> AudioStream:
	assert(sfx_data != null, "Sfx2D: Не назначен SfxData ресурс!")
	
	var stream: AudioStream = sfx_data.sfx_dict.get(sfx_name)
	if stream == null:
		push_warning("Sfx2D: Звук с именем '" + sfx_name + "' не найден.")
		
	return stream
