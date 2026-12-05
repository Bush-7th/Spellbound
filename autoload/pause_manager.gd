extends Node

const PAUSE_MENU := preload("res://scenes/ui/pause_menu.tscn")
const SETTINGS_OVERLAY := preload("res://scenes/ui/settings_overlay.tscn")

var pause_menu: CanvasLayer
var settings_overlay: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.name != &"Game":
		return

	get_viewport().set_input_as_handled()
	if is_instance_valid(settings_overlay):
		settings_overlay.queue_free()
	elif get_tree().paused:
		close_pause_menu()
	else:
		open_pause_menu()


func open_pause_menu() -> void:
	get_tree().paused = true
	if not is_instance_valid(pause_menu):
		pause_menu = PAUSE_MENU.instantiate()
		get_tree().root.add_child(pause_menu)
	pause_menu.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	pause_menu.show()
	#pause_menu.focus_resume_button()


func close_pause_menu() -> void:
	if is_instance_valid(pause_menu):
		pause_menu.hide()
		pause_menu.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false


func open_settings_over_pause() -> void:
	if is_instance_valid(settings_overlay):
		return
	pause_menu.hide()
	pause_menu.process_mode = Node.PROCESS_MODE_DISABLED
	settings_overlay = SETTINGS_OVERLAY.instantiate()
	settings_overlay.is_over_pause = true
	settings_overlay.tree_exited.connect(_on_settings_closed)
	get_tree().root.add_child(settings_overlay)


func _on_settings_closed() -> void:
	settings_overlay = null
	open_pause_menu()
