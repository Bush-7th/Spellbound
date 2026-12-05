class_name Sfx2DPlayer
extends AudioStreamPlayer2D

var _playback: AudioStreamPlaybackPolyphonic
static var sfx_data: SfxData = preload("res://assets/sfx/world_sfx_data.tres")

func _init() -> void:
	max_distance = 600.0

func _ready() -> void:
	# Создаем полифонический поток, если в инспекторе не назначен другой
	if stream == null:
		stream = AudioStreamPolyphonic.new()
	
	# Запускаем плеер заранее, чтобы получить playback
	play()
	_playback = get_stream_playback() as AudioStreamPlaybackPolyphonic
	assert(_playback != null, "Sfx2DPlayer: Не удалось получить AudioStreamPlaybackPolyphonic!")

func play_sfx(sfx_name: StringName) -> void:
	assert(sfx_data != null, "sfx_data пустой. Сделайте с этим что-нибудь.")
	
	var sfx_stream: AudioStream = sfx_data.sfx_dict.get(sfx_name)
	if sfx_stream == null:
		push_warning("Sfx2D: Звук с именем '" + sfx_name + "' не найден.")
		
	if sfx_stream != null and _playback != null:
		_playback.play_stream(sfx_stream)
