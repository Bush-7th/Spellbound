extends CanvasLayer


func focus_resume_button() -> void:
	%ResumeButton.grab_focus()


func _on_resume_button_pressed() -> void:
	PauseManager.close_pause_menu()


func _on_settings_button_pressed() -> void:
	PauseManager.open_settings_over_pause()


func _on_main_menu_button_pressed() -> void:
	PauseManager.close_pause_menu()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
