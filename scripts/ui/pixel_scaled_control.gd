extends Control

@onready var _layout_size := size.round()

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_to_window)
	_fit_to_window()

func _fit_to_window() -> void:
	var viewport := get_viewport()
	var to_pixels := viewport.get_final_transform()
	var screen := to_pixels * viewport.get_visible_rect()
	var screen_size := screen.size.round()
	var fit := screen_size / _layout_size
	var fit_scale := minf(fit.x, fit.y)
	# Keep the entire UI accessible if the window is smaller than the authored layout.
	var pixel_scale := floorf(fit_scale) if fit_scale >= 1.0 else fit_scale
	scale = Vector2.ONE * pixel_scale / to_pixels.get_scale()
	var inset := ((screen_size - _layout_size * pixel_scale) * 0.5).floor()
	position = to_pixels.affine_inverse() * (screen.position + inset)
