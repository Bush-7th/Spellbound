@abstract
class_name MissionFactory extends RefCounted

func build() -> Mission:
	_prebuild()
	var count := _get_layer_count()
	assert(count > 0, "A mission needs a starting layer")
	var mission := Mission.new(_make_objectives(), count)
	_build_layer(0, _select_chunks(0), mission)
	if count > 1:
		mission._start_secondary_generation(self)
	_postbuild()
	if count == 1:
		_postbuild_complete()
	return mission

func _prebuild() -> void: pass
@abstract func _get_layer_count() -> int
@abstract func _make_objectives() -> Array[MissionObjective]
@abstract func _make_map(layer: int) -> Node2D
## Selection runs off the main thread for secondary layers. Only read metadata here.
func _select_chunks(_layer: int) -> Array[Chunk]: return []
func _populate_map(_index: int, _layer: Node2D, _chunks: Array[Chunk], _mission: Mission) -> void: pass
func _postbuild() -> void: pass
func _postbuild_complete() -> void: pass

func _build_layer(index: int, chunks: Array[Chunk], mission: Mission) -> void:
	var layer := _make_map(index)
	_populate_map(index, layer, chunks, mission)
	mission._publish_layer(index, layer)

func _generate_map_secondary(layer_count: int, build_layer: Callable, finish: Callable) -> void:
	for i in range(1, layer_count):
		build_layer.call_deferred(i, _select_chunks(i))
	finish.call_deferred()
