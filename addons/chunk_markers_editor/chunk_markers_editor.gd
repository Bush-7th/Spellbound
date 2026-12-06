@tool
extends EditorPlugin

const MARKER_PROPERTIES: Array[StringName] = [&"player_entrance_markers", &"enemy_spawn_positions"]
const PICK_RADIUS := 8.0
const CLICK_TOLERANCE := 4.0

var _picker: OptionButton
var _markers: ChunkMarkers
var _pressed_button := MOUSE_BUTTON_NONE
var _index := -1
var _before: PackedVector2Array
var _press_position: Vector2
var _grab_offset: Vector2
var _preview: Vector2

func _enter_tree() -> void:
	_picker = OptionButton.new()
	_picker.add_item("Player entrances")
	_picker.add_item("Enemy spawns")
	_picker.tooltip_text = "Left-click to add, drag to move, right-click to remove."
	_picker.item_selected.connect(_on_type_selected)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, _picker)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	_on_selection_changed()

func _exit_tree() -> void:
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)
	_cancel_gesture()
	remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, _picker)
	_picker.free()

func _handles(object: Object) -> bool:
	return object is ChunkMarkers

func _on_selection_changed() -> void:
	_cancel_gesture()
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	_markers = nodes[0] as ChunkMarkers if nodes.size() == 1 else null
	_picker.visible = _markers != null

func _on_type_selected(_item: int) -> void:
	_cancel_gesture()

func _cancel_gesture() -> void:
	if _pressed_button == MOUSE_BUTTON_NONE:
		return
	_pressed_button = MOUSE_BUTTON_NONE
	_index = -1
	_before = PackedVector2Array()
	update_overlays()

func _viewport_transform() -> Transform2D:
	var viewport := EditorInterface.get_editor_viewport_2d()
	return viewport.global_canvas_transform * _markers.get_global_transform_with_canvas()

func _nearest(points: PackedVector2Array, position: Vector2, transform: Transform2D) -> int:
	var nearest := -1
	var distance_limit := (PICK_RADIUS * EditorInterface.get_editor_scale()) ** 2
	for i in points.size():
		var distance := position.distance_squared_to(transform * points[i])
		if distance <= distance_limit:
			nearest = i
			distance_limit = distance
	return nearest

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if !is_instance_valid(_markers) || !_markers.is_visible_in_tree():
		return false
	if event is InputEventKey:
		if _pressed_button != MOUSE_BUTTON_NONE && event.pressed && event.keycode == KEY_ESCAPE:
			_cancel_gesture()
			return true
	elif event is InputEventMouseMotion && _pressed_button != MOUSE_BUTTON_NONE:
		return _update_gesture(event)
	elif event is InputEventMouseButton && event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			var plain_click: bool = event.get_modifiers_mask() == 0 && !Input.is_key_pressed(KEY_SPACE)
			if _pressed_button == MOUSE_BUTTON_NONE && plain_click:
				return _begin_gesture(event)
		elif event.button_index == _pressed_button:
			if !event.canceled:
				_finish_gesture(event.position)
			_cancel_gesture()
			return true
	return false

func _begin_gesture(event: InputEventMouseButton) -> bool:
	var points: PackedVector2Array = _markers.get(MARKER_PROPERTIES[_picker.selected])
	var transform := _viewport_transform()
	var index := _nearest(points, event.position, transform)
	if event.button_index == MOUSE_BUTTON_RIGHT && index < 0:
		return false
	_pressed_button = event.button_index
	_index = index
	_before = points.duplicate()
	_press_position = event.position
	if index >= 0 && _pressed_button == MOUSE_BUTTON_LEFT:
		_preview = points[index]
		_grab_offset = _preview - transform.affine_inverse() * event.position
		update_overlays()
	return true

func _update_gesture(event: InputEventMouseMotion) -> bool:
	var mask := MOUSE_BUTTON_MASK_LEFT if _pressed_button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	if !(event.button_mask & mask):
		_cancel_gesture()
		return false
	if _pressed_button == MOUSE_BUTTON_LEFT && _index >= 0:
		_preview = _viewport_transform().affine_inverse() * event.position + _grab_offset
		update_overlays()
	return true

func _finish_gesture(position: Vector2) -> void:
	var property := MARKER_PROPERTIES[_picker.selected]
	if _markers.get(property) != _before:
		return
	var after := _before.duplicate()
	var action: String
	var transform := _viewport_transform()
	if _pressed_button == MOUSE_BUTTON_RIGHT:
		if _nearest(_before, position, transform) != _index:
			return
		after.remove_at(_index)
		action = "Remove chunk marker"
	elif _index >= 0:
		var point := transform.affine_inverse() * position + _grab_offset
		if point.is_equal_approx(_before[_index]):
			return
		after[_index] = point
		action = "Move chunk marker"
	else:
		if position.distance_to(_press_position) > CLICK_TOLERANCE * EditorInterface.get_editor_scale():
			return
		after.append(transform.affine_inverse() * position)
		action = "Add chunk marker"
	var history := get_undo_redo()
	history.create_action(action)
	history.add_do_property(_markers, property, after)
	history.add_undo_property(_markers, property, _before)
	history.commit_action()

func _forward_canvas_draw_over_viewport(overlay: Control) -> void:
	if _pressed_button == MOUSE_BUTTON_LEFT && _index >= 0 && is_instance_valid(_markers):
		var transform := _viewport_transform()
		var tip := transform * _preview
		var color := Color.AQUA if _picker.selected == 0 else Color.WEB_MAROON
		overlay.draw_line(transform * _before[_index], tip, color)
		overlay.draw_circle(tip, PICK_RADIUS * EditorInterface.get_editor_scale(), color, false, 2.0, true)
