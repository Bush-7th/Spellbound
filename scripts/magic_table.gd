class_name MagicTable extends Interactable

@export var ui: Control
@export var spell_builder: SpellBuilderUI

func _on_triggered() -> void:
	spell_builder.inventory.grant_camp_starter_items()
	spell_builder.open_equipment(ui)
