@tool
class_name Autoscale extends Panel

@export var resolution: Vector2 = Vector2(480, 270)
@export_tool_button("Update scale") var _button = update_scale

signal scale_updated

func _notification(what: int) -> void:
	const update: PackedInt32Array = [
		NOTIFICATION_RESIZED,
		NOTIFICATION_ENTER_CANVAS,
		NOTIFICATION_LOCAL_TRANSFORM_CHANGED,
		NOTIFICATION_TRANSFORM_CHANGED,
		NOTIFICATION_ENTER_TREE
	]
	if what in update:
		update_scale()

func update_scale() -> void:
	scale = size / resolution
	scale_updated.emit()
