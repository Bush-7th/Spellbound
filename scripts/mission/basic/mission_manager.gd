class_name MissionManager extends Node

# Keep the wait tied to the scene when a caller retains the Mission after teardown.
signal _layer_ready(index: int)

const MISSION_SCENE := "res://scenes/mission/main.tscn"

static var _active: MissionManager
static var _opening_scene := false

static var current: Mission:
	get: return _active._mission if _active != null else null
static var player: PlayerCharacter:
	get: return _active._player if _active != null else null
static var active_layer: int:
	get: return _active._layer_index if _active != null else -1

var _startup_factory: MissionFactory
var _mission: Mission
var _player: PlayerCharacter
var _camera: GameCamera
var _director_bounds: Rect2
var _chunks: Node2D
var _layer_index := -1
# Only the latest request can commit after waiting for generation.
var _transition_request := 0

static func start_mission(factory: MissionFactory) -> void:
	assert(factory != null)
	assert(_active == null && !_opening_scene, "A mission is already starting or active")
	_opening_scene = true
	_open_scene.call_deferred(factory)

static func _open_scene(factory: MissionFactory) -> void:
	if _active != null:
		_opening_scene = false
		return
	var scene := (load(MISSION_SCENE) as PackedScene).instantiate() as MissionManager
	scene._startup_factory = factory
	var tree := Engine.get_main_loop() as SceneTree
	var result := tree.change_scene_to_node(scene)
	if result != OK:
		scene.free()
		_opening_scene = false
		push_error("Could not open mission scene: %s" % error_string(result))

static func is_player(body: Node2D) -> bool:
	return body != null && body == player

## The target path is relative to the destination layer. The optional predicate
## is evaluated before travel, including after a wait for layer generation.
static func perform_transition(layer: int, target: NodePath, can_transition := Callable()) -> void:
	assert(_active != null, "A mission must be active to travel")
	assert(layer >= 0 && layer < current.map.size(), "Invalid mission destination layer")
	_active._transition_request += 1
	_active._transition.call_deferred(layer, target, can_transition, _active._transition_request)

func _begin(factory: MissionFactory, chunks: Node2D, placeholder: InstancePlaceholder, camera: GameCamera) -> void:
	assert(_active == null, "Only one mission can be active")
	_chunks = chunks
	_camera = camera
	_director_bounds = camera.default_director.bounds
	_mission = factory.build()
	_player = placeholder.create_instance(true) as PlayerCharacter
	assert(_player != null, "The mission placeholder must instantiate a PlayerCharacter")
	_camera.player = _player
	_active = self
	_opening_scene = false
	_mission.layer_ready.connect(_layer_ready.emit)
	_arrive(0, _mission.start_marker)

func _transition(layer: int, target: NodePath, can_transition: Callable, request: int) -> void:
	while _active == self && request == _transition_request:
		if _mission.map[layer] != null:
			if !is_instance_valid(_player):
				return
			if !can_transition.is_null() && (!can_transition.is_valid() || !can_transition.call()):
				return
			_arrive(layer, target)
			return
		await _layer_ready

func _arrive(index: int, target: NodePath) -> void:
	var layer := _mission.map[index]
	var marker := layer.get_node_or_null(target) as Marker2D
	assert(marker != null, "Mission arrival requires a Marker2D: %s" % target)
	if _layer_index != index:
		if _layer_index >= 0:
			_chunks.remove_child(_mission.map[_layer_index])
		_chunks.add_child(layer)
		_layer_index = index
	_update_camera_bounds(layer, _mission.get_horizontal_extent(index))
	_player.teleport_to(marker.global_position)
	_camera.snap_to_player()

func _update_camera_bounds(layer: Node2D, extent: Vector2) -> void:
	var director := _camera.default_director
	var bounds := _director_bounds
	if extent.y > extent.x:
		var to_director := director.global_transform.affine_inverse() * layer.global_transform
		var left := to_director * Vector2(extent.x, 0)
		var right := to_director * Vector2(extent.y, 0)
		bounds.position.x = minf(left.x, right.x)
		bounds.size.x = absf(right.x - left.x)
	director.bounds = bounds

func _exit_tree() -> void:
	if _active != self:
		return
	_active = null
	_mission.layer_ready.disconnect(_layer_ready.emit)
	_chunks.remove_child(_mission.map[_layer_index])
	_layer_index = -1
	_player = null
	_mission = null
