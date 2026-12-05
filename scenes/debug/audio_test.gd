extends Node2D

# Укажи здесь имя звука, которое точно есть в твоем world_sfx_data.tres
const TEST_SFX_NAME: StringName = &"step"
@onready var sfx_player: Sfx2DPlayer = $Sfx2DPlayer

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var click_pos := get_global_mouse_position()
		sfx_player.global_position = click_pos
		sfx_player.play_sfx(TEST_SFX_NAME)
		print("Звук запущен в координатах: ", click_pos)
