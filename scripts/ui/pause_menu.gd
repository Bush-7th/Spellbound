extends CanvasLayer

@onready var btn_resume: Button = %ResumeButton
@onready var btn_settings: Button = %SettingsButton
@onready var btn_main_menu: Button = %MainMenuButton

func _on_resume_pressed():
	PauseManager.close_pause_menu()

func _on_settings_pressed():
	PauseManager.open_settings_over_pause()

func _on_main_menu_pressed():
	PauseManager.close_pause_menu()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
