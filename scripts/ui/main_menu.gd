extends Control

const SETTINGS_OVERLAY := preload("res://scenes/ui/settings_overlay.tscn")


func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/debug/node_2d.tscn")


func _on_settings_button_pressed() -> void:
	add_child(SETTINGS_OVERLAY.instantiate())


func _on_quit_button_pressed() -> void:
	get_tree().quit()
