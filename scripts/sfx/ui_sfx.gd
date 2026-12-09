class_name UISfx
extends Node

static var sfx_data: SfxData = preload("res://assets/sfx/ui_sfx_data.tres")

static var playback: AudioStreamPlaybackPolyphonic

static func play_sfx(sfx_name: StringName) -> void:
	assert(sfx_data != null, "UISfx: Не назначен SfxData ресурс!")
	var stream: AudioStream = sfx_data.sfx_dict.get(sfx_name)
	if stream != null:
		playback.play_stream(stream)
	else:
		push_warning("UISfx: Звук с именем '" + sfx_name + "' не найден.")
