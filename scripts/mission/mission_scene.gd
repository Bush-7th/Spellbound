extends Node2D

## Assign the player under Persistent. It stays in the tree across layer changes.
@export var player: CharacterBody2D:
	set(value):
		player = value
		if mission != null:
			mission.player = value
			_pending_entrance = null
			if active_layer == 0:
				_place_at_start()

@export var start_marker: NodePath = ^"LeftArrival"
var mission: Mission
var active_layer := -1
var _pending_entrance: MissionEntrance
@onready var _chunks: Node2D = $Chunks

func _ready() -> void:
	if mission == null:
		mission = ForestMissionFactory.new().build()
	mission.player = player
	mission.layer_ready.connect(_on_layer_ready)
	for index in mission.map.size():
		if mission.map[index] != null:
			_on_layer_ready(index)
	_mount_layer(0)
	_place_at_start()

func _place_at_start() -> void:
	if is_instance_valid(player):
		var marker := mission.map[0].get_node(start_marker) as Marker2D
		_teleport_player(marker)

func _on_layer_ready(index: int) -> void:
	var layer := mission.map[index]
	for area in layer.find_children("*", "Area2D", true, false):
		if area is MissionEntrance:
			area.body_entered.connect(_on_entrance_entered.bind(area))
			area.body_exited.connect(_on_entrance_exited.bind(area))
	if _pending_entrance != null && _pending_entrance.destination_layer == index:
		_try_travel.call_deferred()

func _on_entrance_entered(body: Node2D, entrance: MissionEntrance) -> void:
	if mission.is_player(body):
		_pending_entrance = entrance
		_try_travel.call_deferred()

func _on_entrance_exited(body: Node2D, entrance: MissionEntrance) -> void:
	if mission.is_player(body) && _pending_entrance == entrance:
		_pending_entrance = null

func _try_travel() -> void:
	var entrance := _pending_entrance
	if entrance == null || !is_inside_tree() || !is_instance_valid(player):
		return
	if !entrance.is_inside_tree() || !entrance.overlaps_body(player):
		_pending_entrance = null
		return
	var index := entrance.destination_layer
	assert(index >= 0 && index < mission.map.size(), "Invalid entrance destination")
	var destination := mission.map[index]
	if destination == null:
		return
	var arrival := destination.get_node(entrance.arrival_marker) as Marker2D
	assert(arrival != null, "Entrance requires a destination marker")
	_pending_entrance = null
	_mount_layer(index)
	_teleport_player(arrival)

func _teleport_player(marker: Marker2D) -> void:
	# A kinematic move takes a physics step. Apply the teleport immediately so
	# newly mounted areas cannot detect the player at the previous position.
	var body := player.get_rid()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_STATIC)
	player.global_position = marker.global_position
	player.force_update_transform()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_KINEMATIC)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, player.global_transform)
	player.reset_physics_interpolation()

func _mount_layer(index: int) -> void:
	if active_layer == index:
		return
	if active_layer >= 0:
		_chunks.remove_child(mission.map[active_layer])
	_chunks.add_child(mission.map[index])
	active_layer = index

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE && active_layer >= 0:
		_chunks.remove_child(mission.map[active_layer])
