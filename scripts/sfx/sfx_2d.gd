class_name Sfx2D
extends RefCounted

static var sfx_data: SfxData = preload("res://assets/sfx/world_sfx_data.tres")

# Храним словари формата {"player": AudioStreamPlayer2D, "playback": AudioStreamPlaybackPolyphonic}
static var pool: Array[Dictionary] = []
static var _next_index: int = 0

static func play_sfx(sfx_name: StringName, global_pos: Vector2) -> void:
	if not sfx_data:
		push_error("Sfx2D: Не назначен SfxData ресурс!")
		return
	if pool.is_empty():
		push_error("Sfx2D: Пул плееров пуст! Добавьте узел Sfx2DPlayer на сцену.")
		return
		
	var stream: AudioStream = sfx_data.sfx_dict.get(sfx_name)
	if stream != null:
		var entry := _get_next_entry()
		var player: AudioStreamPlayer2D = entry["player"]
		var playback: AudioStreamPlaybackPolyphonic = entry["playback"]
		
		player.global_position = global_pos
		if playback:
			playback.play_stream(stream)
	else:
		push_warning("Sfx2D: Звук с именем '" + sfx_name + "' не найден.")

static func _get_next_entry() -> Dictionary:
	var entry := pool[_next_index]
	_next_index = (_next_index + 1) % pool.size()
	return entry
