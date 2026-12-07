extends SubViewport

@export var autoscale: Autoscale

func _ready() -> void:
	autoscale.scale_updated.connect(_update_scale)
	_update_scale.call_deferred()

func _update_scale() -> void:
	print(get_visible_rect().size)
	size_2d_override = Vector2i(Vector2(size) / autoscale.get_inverse_scale())
