extends CanvasLayer

const KEY_BINDS_OVERLAY := preload("res://scenes/ui/key_binds_overlay.tscn")
const FPS_OPTIONS := [30, 60, 144, 0]

@onready var volume_slider: HSlider = %Volume_HSlider
@onready var fps_option_button: OptionButton = %Fps_OptionButton
@onready var vsync_checkbox: CheckBox = %VSync_CheckBox
@onready var fullscreen_checkbox: CheckBox = %FullScreen_CheckBox
@onready var en_button: Button = %EN_Button
@onready var ru_button: Button = %RU_Button
@onready var background: ColorRect = %ColorRect

var is_over_pause := false
var pending_settings: Dictionary


func _ready() -> void:
	background.theme_type_variation = &"PauseOverlayBackground" if is_over_pause else &"MenuOverlayBackground"
	pending_settings = SettingsManager.settings.duplicate()
	volume_slider.set_value_no_signal(float(pending_settings.Volume))
	var fps_index := FPS_OPTIONS.find(int(pending_settings.MaxFPS))
	fps_option_button.select(fps_index if fps_index >= 0 else FPS_OPTIONS.size() - 1)
	vsync_checkbox.set_pressed_no_signal(int(pending_settings.VSync) != DisplayServer.VSYNC_DISABLED)
	fullscreen_checkbox.set_pressed_no_signal(pending_settings.Fullscreen)
	_update_language_buttons()


func _on_volume_slider_value_changed(value: float) -> void:
	pending_settings.Volume = value


func _on_fps_option_selected(index: int) -> void:
	pending_settings.MaxFPS = FPS_OPTIONS[index]


func _on_vsync_checkbox_toggled(toggled_on: bool) -> void:
	pending_settings.VSync = DisplayServer.VSYNC_ENABLED if toggled_on else DisplayServer.VSYNC_DISABLED


func _on_fullscreen_checkbox_toggled(toggled_on: bool) -> void:
	pending_settings.Fullscreen = toggled_on


func _on_save_pressed() -> void:
	SettingsManager.settings = pending_settings.duplicate()
	SettingsManager.apply_settings()
	SettingsManager.save_settings()


func _on_back_button_pressed() -> void:
	queue_free()


func _on_key_binds_button_pressed() -> void:
	var key_binds := KEY_BINDS_OVERLAY.instantiate()
	key_binds.is_over_pause = is_over_pause
	key_binds.tree_exited.connect(show)
	hide()
	add_child(key_binds)


func _on_language_pressed(language: String) -> void:
	pending_settings.Language = language
	_update_language_buttons()


func _update_language_buttons() -> void:
	var is_russian: bool = pending_settings.Language == "ru"
	ru_button.theme_type_variation = &"LanguageButtonActive" if is_russian else &"LanguageButtonInactive"
	en_button.theme_type_variation = &"LanguageButtonInactive" if is_russian else &"LanguageButtonActive"
