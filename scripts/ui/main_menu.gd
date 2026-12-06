extends Control

@onready var start_button := $%StartButton
@onready var settings_button := $%SettingsButton
@onready var quit_button := $%QuitButton

func _on_start_button_pressed() -> void:
	#get_tree().change_scene_to_file("res://scenes/debug/node_2d.tscn")
	MissionManager.start_mission(ForestMissionFactory.new())

func _on_settings_button_pressed() -> void:
	var settings_overlay = preload("res://scenes/UI/settings_overlay.tscn").instantiate()
	add_child(settings_overlay)

func _on_quit_button_pressed() -> void:
	get_tree().quit()
