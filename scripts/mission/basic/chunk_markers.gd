@tool
class_name ChunkMarkers extends Node2D

@export var player_entrance_markers: PackedVector2Array:
	set(value):
		player_entrance_markers = value
		queue_redraw()
@export var enemy_spawn_positions: PackedVector2Array:
	set(value):
		enemy_spawn_positions = value
		queue_redraw()

func _notification(what: int) -> void:
	const update_required := [
		NOTIFICATION_TRANSFORM_CHANGED,
		NOTIFICATION_LOCAL_TRANSFORM_CHANGED,
		NOTIFICATION_EDITOR_PRE_SAVE
	]
	if what in update_required:
		queue_redraw()

func _draw() -> void:
	if !Engine.is_editor_hint():
		return
	for marker in player_entrance_markers:
		_draw_cross(marker, 1, Color.AQUA)
	for marker in enemy_spawn_positions:
		_draw_cross(marker, 1, Color.WEB_MAROON)

func _draw_cross(pos: Vector2, width: int, color: Color, extent: int = 5) -> void:
	draw_multiline(
		[
			pos + Vector2.UP * width,
			pos + Vector2.UP * extent,
			pos + Vector2.DOWN * width,
			pos + Vector2.DOWN * extent,
			pos + Vector2.LEFT * width,
			pos + Vector2.LEFT * extent,
			pos + Vector2.RIGHT * width,
			pos + Vector2.RIGHT * extent
		],
		color, width
	)
