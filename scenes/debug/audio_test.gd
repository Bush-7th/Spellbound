extends Node2D

# Укажи здесь имя звука, которое точно есть в твоем world_sfx_data.tres
const TEST_SFX_NAME: StringName = &"step"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var click_pos := get_global_mouse_position()
		Sfx2D.play_sfx(TEST_SFX_NAME, click_pos)
		print("Звук запущен в координатах: ", click_pos)
