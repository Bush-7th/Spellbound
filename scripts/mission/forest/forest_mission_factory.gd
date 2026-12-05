class_name ForestMissionFactory extends MissionFactory

const CHUNKS: ChunkData = preload("res://scenes/chunks/forest/forest.tres")
const ENTRANCE := preload("res://scenes/mission/forest_entrance.tscn")
const EXIT := preload("res://scenes/mission/forest_exit.tscn")
const LAYER_COUNT := 3
const CHUNKS_PER_LAYER := 3

func _get_layer_count() -> int:
	return LAYER_COUNT

func _make_objectives() -> Array[MissionObjective]:
	return [ReachAreaObjective.new()]

func _select_chunks(_layer: int) -> Array[Chunk]:
	var rng := RandomNumberGenerator.new()
	var choices := CHUNKS.data
	var selected: Array[Chunk] = []
	for i in CHUNKS_PER_LAYER:
		if i > 0:
			choices = []
			for chunk in CHUNKS.data:
				if chunk.left_y == selected[i - 1].right_y:
					choices.append(chunk)
		assert(!choices.is_empty(), "Forest catalog has no matching successor")
		selected.append(choices[rng.randi_range(0, choices.size() - 1)])
	return selected

func _make_map(index: int) -> Node2D:
	var layer := Node2D.new()
	layer.name = "Layer%d" % index
	return layer

func _populate_map(index: int, layer: Node2D, chunks: Array[Chunk], mission: Mission) -> void:
	_place_chunks(layer, chunks)
	var first_ground := layer.get_child(0).get_node(^"Physics") as TileMapLayer
	var last_ground := layer.get_child(-1).get_node(^"Physics") as TileMapLayer
	_add_arrival(layer, &"LeftArrival", first_ground, false)
	_add_arrival(layer, &"RightArrival", last_ground, true)
	if index > 0:
		_add_entrance(layer, _surface(first_ground, 1, false), index - 1, ^"RightArrival", true)
	var right_edge := _surface(last_ground, 1, true)
	if index + 1 < LAYER_COUNT:
		_add_entrance(layer, right_edge, index + 1, ^"LeftArrival", false)
	else:
		var forest_exit := EXIT.instantiate() as ForestExit
		forest_exit.position = right_edge
		layer.add_child(forest_exit)
		var objective := mission.current_objective as ReachAreaObjective
		objective.watch(forest_exit.target_area, mission.is_player)

func _place_chunks(layer: Node2D, chunks: Array[Chunk]) -> void:
	var next_x := 0.0
	for definition in chunks:
		var chunk := definition.scene.instantiate() as Node2D
		var ground := chunk.get_node(^"Physics") as TileMapLayer
		var bounds := ground.get_used_rect()
		var tile_width := ground.tile_set.tile_size.x
		assert(bounds.has_area(), "Forest chunks need occupied terrain")
		chunk.position = Vector2(next_x - ground.position.x - bounds.position.x * tile_width, 0)
		next_x += bounds.size.x * tile_width
		layer.add_child(chunk, true)

## Walkable surface in layer coordinates, measured inward from a chunk edge.
func _surface(ground: TileMapLayer, inset: int, from_right: bool) -> Vector2:
	var bounds := ground.get_used_rect()
	var x := bounds.end.x - 1 - inset if from_right else bounds.position.x + inset
	for y in range(bounds.position.y, bounds.end.y):
		var cell := Vector2i(x, y)
		var tile := ground.get_cell_tile_data(cell)
		if tile != null && tile.get_collision_polygons_count(0) > 0:
			var top := ground.map_to_local(cell) - Vector2(0, ground.tile_set.tile_size.y * 0.5)
			var chunk := ground.get_parent() as Node2D
			return chunk.transform * ground.transform * top
	assert(false, "Forest entrance column needs a walkable tile")
	return Vector2.ZERO

func _add_arrival(layer: Node2D, marker_name: StringName, ground: TileMapLayer, from_right: bool) -> void:
	var marker := Marker2D.new()
	marker.name = marker_name
	marker.position = _surface(ground, 3, from_right) + Vector2.UP * ground.tile_set.tile_size.y
	layer.add_child(marker)

func _add_entrance(layer: Node2D, surface: Vector2, destination: int, arrival: NodePath, face_left: bool) -> void:
	var entrance := ENTRANCE.instantiate() as MissionEntrance
	entrance.destination_layer = destination
	entrance.arrival_marker = arrival
	entrance.position = surface
	if face_left:
		entrance.get_node("Sign").scale.x = -1
	layer.add_child(entrance, true)
