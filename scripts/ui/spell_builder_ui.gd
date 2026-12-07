extends NinePatchRect


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_dbg()

func _dbg() -> void:
	while true:
		var c := get_viewport().gui_get_hovered_control()
		if c != null && is_instance_valid(c) && c.has_meta(&"slot_id"):
			print(c.get_meta(&"slot_id"))
		await get_tree().create_timer(1).timeout

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
