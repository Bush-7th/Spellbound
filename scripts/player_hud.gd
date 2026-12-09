extends CanvasLayer

@export var player: PlayerCharacter
@export var health_bar: ProgressBar
@export var stamina_bar: ProgressBar
@export var primary_slot: DNDSlot
@export var secondary_slot: DNDSlot


func _ready() -> void:
	if is_instance_valid(player):
		player.health_changed.connect(_on_health_changed)
		player.stamina_changed.connect(_on_stamina_changed)
	if primary_slot != null:
		primary_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if secondary_slot != null:
		secondary_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PlayerData.equipped_spell_changed.connect(_update_equipped_slot)
	_update_equipped_slot(PlayerInventory.SpellSlot.PRIMARY, PlayerData.get_equipped_spell(PlayerInventory.SpellSlot.PRIMARY))
	_update_equipped_slot(PlayerInventory.SpellSlot.SECONDARY, PlayerData.get_equipped_spell(PlayerInventory.SpellSlot.SECONDARY))


func _update_equipped_slot(slot: PlayerInventory.SpellSlot, spell: Spell) -> void:
	var icon := primary_slot if slot == PlayerInventory.SpellSlot.PRIMARY else secondary_slot
	if icon != null:
		icon.texture = spell.get_icon() if spell != null else null


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = current
