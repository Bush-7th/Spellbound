class_name Mission extends RefCounted

var _objectives: Array[MissionObjective]
var current_objective: MissionObjective:
	get: return null if _objectives.is_empty() else _objectives[0]

var _map: Array[Node2D]
## Read-only snapshot. A null slot is a layer still being generated.
var map: Array[Node2D]:
	get: return _map
## Path to the initial arrival marker, relative to layer zero.
var start_marker: NodePath

signal current_objective_updated
signal layer_ready(index: int)

var _factory: MissionFactory
var _generation_task := -1
var _horizontal_extents: PackedVector2Array

func _init(objectives: Array[MissionObjective], layer_count: int = 0):
	_map.resize(layer_count)
	_map.make_read_only()
	_horizontal_extents.resize(layer_count)
	_objectives = objectives.duplicate()
	for obj in _objectives:
		obj.completed.connect(_on_objective_completed.bind(obj), ConnectFlags.CONNECT_ONE_SHOT)
		obj.updated.connect(current_objective_updated.emit)

func _on_objective_completed(obj: MissionObjective) -> void:
	_objectives.erase(obj)
	obj.updated.disconnect(current_objective_updated.emit)
	current_objective_updated.emit()

## Minimum and maximum terrain X in layer-local coordinates.
func get_horizontal_extent(index: int) -> Vector2:
	return _horizontal_extents[index]

func _set_horizontal_extent(index: int, extent: Vector2) -> void:
	_horizontal_extents[index] = extent

func _publish_layer(index: int, layer: Node2D) -> void:
	assert(layer != null && _map[index] == null)
	var layers := _map.duplicate()
	layers[index] = layer
	layers.make_read_only()
	_map = layers
	layer_ready.emit(index)

func _start_secondary_generation(factory: MissionFactory) -> void:
	_factory = factory
	var generate := factory._generate_map_secondary.bind(_map.size(), _build_layer, _finish_generation)
	_generation_task = WorkerThreadPool.add_task(generate, true, "Generate mission layers")

func _build_layer(index: int, chunks: Array[Chunk]) -> void:
	_factory._build_layer(index, chunks, self)

func _finish_generation() -> void:
	WorkerThreadPool.wait_for_task_completion(_generation_task)
	_generation_task = -1
	_factory._postbuild_complete()
	_factory = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _generation_task != -1:
			WorkerThreadPool.wait_for_task_completion(_generation_task)
		for layer in _map:
			if is_instance_valid(layer) && !layer.get_parent():
				layer.free()
