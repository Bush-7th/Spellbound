class_name MissionEntrance extends Area2D

@export var destination_layer: int
## Path to a Marker2D relative to the destination layer root.
@export var arrival_marker: NodePath

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if MissionManager.is_player(body):
		MissionManager.perform_transition(destination_layer, arrival_marker, _player_is_inside)

func _player_is_inside() -> bool:
	var player := MissionManager.player
	return is_inside_tree() && is_instance_valid(player) && overlaps_body(player)
