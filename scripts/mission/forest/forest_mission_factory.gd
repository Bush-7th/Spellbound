class_name ForestMissionFactory extends MissionFactory

const CHUNKS: ChunkData = preload("res://scenes/chunks/forest/forest.tres")
const ENTRANCE := preload("res://scenes/mission/forest_entrance.tscn")
const EXIT := preload("res://scenes/mission/forest_exit.tscn")
const ENEMY := preload("res://scenes/enemies/enemy.tscn")
const LAYER_COUNT := 3
const CHUNKS_PER_LAYER := 3
const ARRIVAL_CLEARANCE := 16.0
const MIN_ENEMIES := 5
const MAX_ENEMIES := 10
const REMAINING_ENEMIES := &"_forest_remaining_enemies"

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
	var width := _place_chunks(layer, chunks)
	mission._set_horizontal_extent(index, Vector2(0, width))
	if index == 0:
		mission.start_marker = ^"LeftArrival"
	var first_ground := layer.get_child(0).get_node(^"Physics") as TileMapLayer
	var last_ground := layer.get_child(-1).get_node(^"Physics") as TileMapLayer
	_add_arrival(layer, &"LeftArrival", first_ground, false)
	_add_arrival(layer, &"RightArrival", last_ground, true)
	if index > 0:
		var left_edge := _surface(first_ground, 0, false)
		left_edge.x -= first_ground.tile_set.tile_size.x * 0.5
		_add_entrance(layer, left_edge, index - 1, ^"RightArrival", true)
	var right_edge := _surface(last_ground, 1, true)
	if index + 1 < LAYER_COUNT:
		_add_entrance(layer, right_edge, index + 1, ^"LeftArrival", false)
	else:
		var forest_exit := EXIT.instantiate() as ForestExit
		forest_exit.position = right_edge
		layer.add_child(forest_exit)
		var objective := mission.current_objective as ReachAreaObjective
		objective.watch(forest_exit.target_area, MissionManager.is_player)
	_spawn_enemies(layer, index, mission)

func _spawn_enemies(layer: Node2D, index: int, mission: Mission) -> void:
	var positions: Array[Vector2] = []
	for chunk in layer.get_children():
		var markers := chunk.get_node_or_null(^"ChunkMarkers") as ChunkMarkers
		if markers == null:
			continue
		var to_layer: Transform2D = chunk.transform * markers.transform
		for position in markers.enemy_spawn_positions:
			positions.append(to_layer * position)

	positions.shuffle()
	var remaining: int = randi_range(MIN_ENEMIES, MAX_ENEMIES) if index == 0 else mission.get_meta(REMAINING_ENEMIES)
	var count := mini(positions.size(), ceili(float(remaining) / (LAYER_COUNT - index)))
	for i in count:
		var enemy := ENEMY.instantiate() as EnemyCharacter
		enemy.position = positions[i]
		layer.add_child(enemy, true)
	if index + 1 < LAYER_COUNT:
		mission.set_meta(REMAINING_ENEMIES, remaining - count)
	else:
		mission.remove_meta(REMAINING_ENEMIES)

func _place_chunks(layer: Node2D, chunks: Array[Chunk]) -> float:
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
	return next_x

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
	marker.position = _arrival_surface(ground, from_right) + Vector2.UP * ARRIVAL_CLEARANCE
	layer.add_child(marker)

func _arrival_surface(ground: TileMapLayer, from_right: bool) -> Vector2:
	var chunk := ground.get_parent() as Node2D
	var markers := chunk.get_node_or_null(^"ChunkMarkers") as ChunkMarkers
	if markers == null || markers.player_entrance_markers.is_empty():
		return _surface(ground, 3, from_right)

	var to_layer := chunk.transform * ground.transform
	var hint := markers.transform * markers.player_entrance_markers[0]
	for point in markers.player_entrance_markers:
		var candidate := markers.transform * point
		var closer_to_edge := candidate.x > hint.x if from_right else candidate.x < hint.x
		if closer_to_edge:
			hint = candidate
	var local_hint := ground.transform.affine_inverse() * hint
	var bounds := ground.get_used_rect()
	var column := ground.local_to_map(local_hint).x
	var nearest := INF
	var surface := local_hint
	var solid_above := false
	for y in range(bounds.position.y, bounds.end.y):
		var cell := Vector2i(column, y)
		var tile := ground.get_cell_tile_data(cell)
		var solid := tile != null && tile.get_collision_polygons_count(0) > 0
		if solid && !solid_above:
			var top := ground.map_to_local(cell).y - ground.tile_set.tile_size.y * 0.5
			var distance := absf(top - local_hint.y)
			if distance < nearest:
				nearest = distance
				surface.y = top
		solid_above = solid
	assert(nearest < INF, "Player arrival hint has no walkable surface in %s: %s" % [chunk.scene_file_path, hint])
	return to_layer * surface

func _add_entrance(layer: Node2D, surface: Vector2, destination: int, arrival: NodePath, face_left: bool) -> void:
	var entrance := ENTRANCE.instantiate() as MissionEntrance
	entrance.destination_layer = destination
	entrance.arrival_marker = arrival
	entrance.position = surface
	var flag := entrance.get_node(^"Sprite2D") as Sprite2D
	flag.flip_h = face_left
	layer.add_child(entrance, true)
