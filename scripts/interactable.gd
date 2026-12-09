@abstract class_name Interactable extends Area2D

var interactable := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D):
	if body is PlayerCharacter:
		interactable = true

func _on_body_exited(body: Node2D):
	if body is PlayerCharacter:
		interactable = false

func _process(_delta: float) -> void:
	if interactable && Input.is_action_just_pressed(&"up"):
		_on_triggered()

@abstract func _on_triggered()
