extends Node

const SETTINGS_PATH := "user://settings.json"
const CONTROLS_PATH := "user://controls.json"

# Эти ключи используются в существующих файлах настроек.
const DEFAULT_SETTINGS := {
	Volume = 100.0,
	VSync = DisplayServer.VSYNC_ENABLED,
	Fullscreen = false,
	Language = "ru",
	MaxFPS = 0,
}
const DEFAULT_BINDINGS := {
	look_up = KEY_W,
	look_down = KEY_S,
	move_left = KEY_A,
	move_right = KEY_D,
	jump = KEY_SPACE,
	dash = KEY_SHIFT,
	dodge = KEY_CTRL,
}

var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var bindings: Dictionary = DEFAULT_BINDINGS.duplicate()


func _ready() -> void:
	settings = _load_values(SETTINGS_PATH, DEFAULT_SETTINGS)
	bindings = _load_values(CONTROLS_PATH, DEFAULT_BINDINGS)
	apply_settings()
	_apply_controls()


func save_settings() -> void:
	_save_values(SETTINGS_PATH, settings)


func apply_settings() -> void:
	Engine.max_fps = int(settings.MaxFPS)
	DisplayServer.window_set_vsync_mode(int(settings.VSync))
	var window_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.Fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(window_mode)

	var master_bus := AudioServer.get_bus_index(&"Master")
	if master_bus != -1:
		var volume := clampf(float(settings.Volume) / 100.0, 0.0, 1.0)
		AudioServer.set_bus_volume_linear(master_bus, volume)

	TranslationServer.set_locale(settings.Language)


func save_controls(new_bindings: Dictionary) -> bool:
	if not _save_values(CONTROLS_PATH, new_bindings):
		return false

	bindings = new_bindings.duplicate()
	_apply_controls()
	return true


func _apply_controls() -> void:
	for action: String in DEFAULT_BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)

		var key := InputEventKey.new()
		key.keycode = int(bindings[action])
		key.physical_keycode = key.keycode
		InputMap.action_add_event(action, key)


func _load_values(path: String, defaults: Dictionary) -> Dictionary:
	var values := defaults.duplicate()
	var file := FileAccess.open(path, FileAccess.READ)
	if file:
		var data: Variant = JSON.parse_string(file.get_as_text())
		if data is Dictionary:
			for key: String in defaults:
				var value: Variant = data.get(key, defaults[key])
				match typeof(defaults[key]):
					TYPE_FLOAT, TYPE_INT:
						if value is float or value is int:
							values[key] = value
					_:
						if typeof(value) == typeof(defaults[key]):
							values[key] = value
	return values

func _save_values(path: String, values: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file or not file.store_string(JSON.stringify(values, "\t")):
		push_warning("Could not save settings to %s" % path)
		return false
	return true
