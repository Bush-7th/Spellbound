class_name Sfx2DPlayer
extends Node

@export var pool_size: int = 32
@export var bus: StringName = &"Master"

func _ready() -> void:
	Sfx2D.pool.clear()
	Sfx2D._next_index = 0
	
	for i in pool_size:
		var player := AudioStreamPlayer2D.new()
		player.bus = bus
		player.max_distance = 600 
		
		var poly := AudioStreamPolyphonic.new()
		player.stream = poly
		add_child(player)
		player.play() # Запускаем заранее, чтобы получить playback
		
		Sfx2D.pool.append({
			"player": player,
			"playback": player.get_stream_playback() as AudioStreamPlaybackPolyphonic
		})
