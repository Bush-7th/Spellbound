class_name DNDItem extends TextureRect

signal inspected(cell: DNDItem)

var item: StaticItemData
var holder: RefCounted

func display(definition: StaticItemData, authored_holder: RefCounted = null) -> void:
	item = definition
	holder = authored_holder
	texture = item.icon if item != null else null

func _gui_input(event: InputEvent) -> void:
	if item != null && event is InputEventMouseButton && event.button_index == MOUSE_BUTTON_LEFT && event.pressed:
		inspected.emit(self)

func _get_drag_data(_at_position: Vector2) -> Variant:
	if item == null:
		return null
	var preview := TextureRect.new()
	preview.texture = texture
	preview.texture_filter = TEXTURE_FILTER_NEAREST
	preview.expand_mode = EXPAND_IGNORE_SIZE
	preview.stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	preview.size = get_global_rect().size
	preview.position = -preview.size / 2
	var wrapper := Control.new()
	wrapper.add_child(preview)
	set_drag_preview(wrapper)
	return Drag.new(self)

class Drag extends RefCounted:
	var source: DNDItem
	var item: StaticItemData
	var holder: RefCounted

	func _init(cell: DNDItem) -> void:
		source = cell
		item = cell.item
		holder = cell.holder

	func is_valid() -> bool:
		return is_instance_valid(source) && item != null && source.item == item && source.holder == holder
