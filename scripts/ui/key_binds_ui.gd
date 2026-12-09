extends CanvasLayer

@onready var action_buttons: Dictionary = {
	look_up = %Up_Button,
	look_down = %Down_Button,
	move_left = %Left_Button,
	move_right = %Right_Button,
	jump = %Jump_Button,
	dash = %Dash_Button,
	dodge = %Dodge_Button,
}
@onready var background: ColorRect = %ColorRect

var is_over_pause := false
var pending_bindings: Dictionary
var waiting_action := ""


func _ready() -> void:
	background.theme_type_variation = &"PauseOverlayBackground" if is_over_pause else &"MenuOverlayBackground"
	pending_bindings = SettingsManager.bindings.duplicate()
	for action: String in SettingsManager.DEFAULT_BINDINGS:
		_refresh_button(action)


func _input(event: InputEvent) -> void:
	if waiting_action.is_empty():
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			queue_free()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode != KEY_ESCAPE:
			pending_bindings[waiting_action] = event.keycode
		_cancel_waiting()


func _refresh_button(action: String) -> void:
	var button: Button = action_buttons[action]
	button.text = OS.get_keycode_string(int(pending_bindings[action]))


func _on_binding_pressed(action: String) -> void:
	_cancel_waiting()
	waiting_action = action
	var button: Button = action_buttons[action]
	button.text = "...нажмите клавишу..." if SettingsManager.settings.Language == "ru" else "...press key..."
	button.disabled = true


func _cancel_waiting() -> void:
	if waiting_action.is_empty():
		return
	var button: Button = action_buttons[waiting_action]
	_refresh_button(waiting_action)
	button.disabled = false
	waiting_action = ""


func _on_apply_pressed() -> void:
	_cancel_waiting()
	if SettingsManager.save_controls(pending_bindings):
		queue_free()
