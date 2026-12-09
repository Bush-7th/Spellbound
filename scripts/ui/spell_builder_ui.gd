class_name SpellBuilderUI extends Control

signal spell_built(spell: Spell)

@export var inventory: PlayerInventory
@export var primary_slot: DNDSlot
@export var secondary_slot: DNDSlot

const CONFLICT_COLOR := Color(1.0, 0.4, 0.4)
const SELECTED_SLOT_COLOR := Color(1.0, 0.85, 0.6)
const NO_SLOT := Vector2i(-1, -1)

var _published: Spell
var _sb: SpellBuilder
var _equipment_overlay: Control
var _paused_world := false
var _editing_slot := PlayerInventory.SpellSlot.PRIMARY
var _draft_dirty := false

var _inventory_changes: Dictionary[int, int] = {}
var _selected: ElementarySpellHolder
var _selected_pos := NO_SLOT
var _inspected: StaticItemData
var _inspected_modifier: ModifierHolder

var _spell_slots: Dictionary[Vector2i, DNDSlot] = {}
var _modifier_slots: Dictionary[int, DNDSlot] = {}
var _inventory_cells: Dictionary[int, DNDItem] = {}
var _layers: Array[Control] = []

@onready var _spell_grid: GridContainer = %Spells
@onready var _modifier_grid: GridContainer = %Modifiers
@onready var _craft_button: Button = %CraftButton

func _ready() -> void:
	if inventory == null:
		inventory = get_node("/root/PlayerData")

	_connect_equipped_slot(primary_slot, PlayerInventory.SpellSlot.PRIMARY)
	_connect_equipped_slot(secondary_slot, PlayerInventory.SpellSlot.SECONDARY)
	for slot: DNDSlot in find_children("Icon", "TextureRect"):
		if slot == primary_slot || slot == secondary_slot:
			continue
		if slot.slot_pos.x < 0:
			_modifier_slots[slot.slot_pos.y] = slot
		else:
			_spell_slots[slot.slot_pos] = slot
		_connect_cell(slot, slot)
	for row in %AddLayer.get_parent().get_children():
		if row is PanelContainer:
			var i := _layers.size()
			_layers.append(row)
			row.find_child("Up").pressed.connect(_move_layer.bind(i, i - 1))
			row.find_child("Down").pressed.connect(_move_layer.bind(i, i + 1))
	for grid: GridContainer in [_spell_grid, _modifier_grid]:
		grid.set_drag_forwarding(Callable(), _can_drop.bind(grid), _drop.bind(grid))
	inventory.inventory_changed.connect(_refresh)
	inventory.equipped_spell_changed.connect(_refresh_equipped_slots.unbind(2))
	visibility_changed.connect(_sync)
	tree_entered.connect(_sync, CONNECT_DEFERRED)
	_sync()

func open(spell: Spell = null) -> void:
	_reset()
	_equipment_overlay = null
	_resume_world()
	_published = spell
	show()
	if is_node_ready():
		_sync()

func open_equipment(overlay: Control) -> void:
	if _equipment_overlay != overlay:
		_reset()
		_equipment_overlay = overlay
	show()
	overlay.show()
	_sync()

func close() -> void:
	if _equipment_overlay != null:
		_equipment_overlay.hide()
	else:
		hide()

func _sync() -> void:
	if !is_visible_in_tree():
		_reset()
		_resume_world()
		return
	if _equipment_overlay != null && !get_tree().paused:
		_paused_world = true
		get_tree().paused = true
	if _sb == null:
		if _equipment_overlay != null:
			_published = inventory.get_equipped_spell(_editing_slot)
		_sb = SpellBuilder.new(_published)
		if _sb.layer_count == 0:
			_sb.add_layer()
		_refresh()

func _reset() -> void:
	_sb = null
	_draft_dirty = false
	_selected = null
	_selected_pos = NO_SLOT
	_inspected = null
	_inspected_modifier = null
	if !_inventory_changes.is_empty():
		var rollback: Dictionary[int, int] = {}
		for id in _inventory_changes:
			rollback[id] = -_inventory_changes[id]
		_inventory_changes.clear()
		var restored := inventory.adjust_multiple(rollback)
		assert(restored, "Inventory must remain under the editor's control while open")

func _exit_tree() -> void:
	_reset()
	_resume_world()

func _resume_world() -> void:
	if _paused_world:
		_paused_world = false
		get_tree().paused = false

func _connect_equipped_slot(control: DNDSlot, slot: PlayerInventory.SpellSlot) -> void:
	if control != null:
		control.mouse_filter = Control.MOUSE_FILTER_STOP
		control.gui_input.connect(_equipped_slot_input.bind(control, slot))

func _equipped_slot_input(event: InputEvent, control: DNDSlot, slot: PlayerInventory.SpellSlot) -> void:
	if !(event is InputEventMouseButton && event.button_index == MOUSE_BUTTON_LEFT && event.pressed):
		return
	control.accept_event()
	if _equipment_overlay == null || _draft_dirty || slot == _editing_slot:
		return
	_reset()
	_editing_slot = slot
	_sync()

func _refresh_equipped_slots() -> void:
	_update_equipped_slot(primary_slot, PlayerInventory.SpellSlot.PRIMARY)
	_update_equipped_slot(secondary_slot, PlayerInventory.SpellSlot.SECONDARY)

func _update_equipped_slot(control: DNDSlot, slot: PlayerInventory.SpellSlot) -> void:
	if control == null:
		return
	var spell := inventory.get_equipped_spell(slot)
	control.texture = spell.get_icon() if spell != null else null
	var selected := _equipment_overlay != null && slot == _editing_slot
	control.get_parent_control().self_modulate = SELECTED_SLOT_COLOR if selected else Color.WHITE
	var locked := _equipment_overlay != null && _draft_dirty && !selected
	control.tooltip_text = tr("Craft or close to switch spell slots.") if locked else ""
	control.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND

func _connect_cell(cell: DNDItem, destination: Control) -> void:
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.inspected.connect(_inspect)
	cell.set_drag_forwarding(cell._get_drag_data, _can_drop.bind(destination), _drop.bind(destination))

func _inspect(cell: DNDItem) -> void:
	_inspected = cell.item
	_inspected_modifier = cell.holder as ModifierHolder
	if cell.holder is ElementarySpellHolder:
		_selected = cell.holder
	_refresh()

func _refresh() -> void:
	if _sb == null:
		return
	_selected_pos = NO_SLOT
	for layer in _layers.size():
		var row := _layers[layer]
		row.visible = layer < _sb.layer_count
		if !row.visible:
			continue
		row.find_child("Remove").disabled = _sb.layer_count == 1
		row.find_child("Up").disabled = !_sb.can_move_layer(layer, layer - 1)
		row.find_child("Down").disabled = !_sb.can_move_layer(layer, layer + 1)
		var spells := _sb.get_spells(layer)
		for index in SpellBuilder.MAX_SPELLS_PER_LAYER:
			var pos := Vector2i(layer, index)
			var spell := spells[index] if index < spells.size() else null
			_update_slot(_spell_slots[pos], spell, index <= spells.size())
			if spell != null && spell == _selected:
				_selected_pos = pos
	if _selected_pos == NO_SLOT:
		_selected = null
	%ModifierContainer.visible = _selected != null
	for index in _modifier_slots:
		var count := _selected.modifiers.size() if _selected != null else 0
		var modifier := _selected.modifiers[index] if index < count else null
		_update_slot(_modifier_slots[index], modifier, index <= count)
	%AddLayer.disabled = !_sb.can_add_layer()
	_craft_button.disabled = !_sb.can_finalize()
	_refresh_equipped_slots()
	_refresh_errors()
	_refresh_inventory()

func _update_slot(cell: DNDSlot, holder: RefCounted, shown: bool) -> void:
	cell.get_parent_control().visible = shown
	cell.display(holder.definition if holder != null else null, holder)
	cell.self_modulate = Color.WHITE

func _refresh_errors() -> void:
	var messages := PackedStringArray()
	var selected_messages := PackedStringArray()
	var inspected_message := ""
	var inspected_index := -1
	if _selected != null && _inspected_modifier != null:
		inspected_index = _selected.modifiers.find(_inspected_modifier)
	for issue in _sb.errors:
		var message := str(issue)
		messages.append(message)
		var pos := Vector2i(issue.layer_index, issue.spell_index)
		if _spell_slots.has(pos):
			_spell_slots[pos].self_modulate = CONFLICT_COLOR
		if _selected == null || pos != _selected_pos:
			continue
		selected_messages.append(message)
		if inspected_index >= 0 && inspected_message.is_empty():
			if inspected_index == issue.modifier_index || issue.conflicting_modifier_indices.has(inspected_index):
				inspected_message = message
		if _modifier_slots.has(issue.modifier_index):
			_modifier_slots[issue.modifier_index].self_modulate = CONFLICT_COLOR
		for index in issue.conflicting_modifier_indices:
			_modifier_slots[index].self_modulate = CONFLICT_COLOR
	var relevant := selected_messages if !selected_messages.is_empty() else messages
	if inspected_message.is_empty() && !relevant.is_empty():
		inspected_message = relevant[0]
	%DraftDiagnostic.text = inspected_message
	%DraftDiagnostic.visible = !relevant.is_empty()
	_craft_button.tooltip_text = "\n".join(messages)

func _refresh_inventory() -> void:
	var counts := inventory.get_counts()
	for id: int in _inventory_cells.keys():
		if !counts.has(id):
			var cell := _inventory_cells[id]
			cell.get_parent().remove_child(cell)
			cell.queue_free()
			_inventory_cells.erase(id)
	for id in counts:
		if _inventory_cells.has(id):
			continue
		var definition := PlayerInventory.REGISTRY.get_item(id)
		var grid := _grid_for(definition)
		if grid == null:
			continue
		var cell := DNDItem.new()
		cell.custom_minimum_size = Vector2(20, 20)
		cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.display(definition)
		_connect_cell(cell, grid)
		grid.add_child(cell)
		_inventory_cells[id] = cell
	if _inspected == null:
		%ViewIcon.texture = null
		%ItemDetails.text = ""
	else:
		%ViewIcon.texture = _inspected.icon
		var title := String(_inspected.constant_name).capitalize()
		%ItemDetails.text = "%s\nAvailable: %d" % [title, inventory.get_count(_inspected.id)]

func _grid_for(item: StaticItemData) -> GridContainer:
	if item is StaticSpellData:
		return _spell_grid
	if item is StaticModifierData:
		return _modifier_grid
	return null

func _add_layer() -> void:
	if _sb.add_layer():
		_draft_dirty = true
		_refresh()

func _move_layer(from: int, to: int) -> void:
	if _sb.move_layer(from, to):
		_draft_dirty = true
		_refresh()

func _layer_removal(layer: int) -> Transfer:
	var transfer := Transfer.new(_sb.remove_layer.bind(layer))
	for spell in _sb.get_spells(layer):
		transfer.refund_spell(spell)
	return transfer

func _remove_layer(layer: int) -> void:
	if _sb.layer_count > 1 && _sb.can_remove_layer(layer):
		_apply(_layer_removal(layer))

func _craft() -> void:
	if _sb != null && _sb.can_finalize():
		var spell := _sb.finalize()
		_published = spell
		_draft_dirty = false
		_inventory_changes.clear()
		if _equipment_overlay != null:
			inventory.set_equipped_spell(_editing_slot, spell)
		spell_built.emit(spell)

func _can_drop(_at: Vector2, data: Variant, target: Control) -> bool:
	var transfer := _transfer(data, target)
	return transfer != null && inventory.can_adjust_multiple(transfer.amounts)

func _drop(_at: Vector2, data: Variant, target: Control) -> void:
	var transfer := _transfer(data, target)
	if transfer != null:
		_apply(transfer)

func _apply(transfer: Transfer) -> void:
	if !inventory.can_adjust_multiple(transfer.amounts):
		return
	transfer.operation.call()
	_draft_dirty = true
	if transfer.edits_selected_modifiers:
		# SpellBuilder replaces the holder when its modifier list changes.
		_selected = _sb.get_spells(_selected_pos.x)[_selected_pos.y]
	if transfer.amounts.is_empty():
		_refresh()
		return
	for id in transfer.amounts:
		var net_change: int = _inventory_changes.get(id, 0) + transfer.amounts[id]
		if net_change == 0:
			_inventory_changes.erase(id)
		else:
			_inventory_changes[id] = net_change
	var applied := inventory.adjust_multiple(transfer.amounts)
	assert(applied, "Transfer was already validated")

func _transfer(data: Variant, target: Control) -> Transfer:
	if _sb == null || data is not DNDItem.Drag || !data.is_valid() || !target.is_visible_in_tree():
		return null
	var drag: DNDItem.Drag = data
	if !is_ancestor_of(drag.source) || drag.source == target:
		return null
	if drag.holder != null && !drag.source.is_visible_in_tree():
		return null
	if drag.holder == null && inventory.get_count(drag.item.id) <= 0:
		return null
	if target is GridContainer:
		if drag.holder == null || target != _grid_for(drag.item):
			return null
		return _return_item(drag.source as DNDSlot)
	var slot := target as DNDSlot
	if slot.slot_pos.x >= 0 && drag.item is StaticSpellData:
		return _spell_drop(drag, slot)
	if slot.slot_pos.x < 0 && drag.item is StaticModifierData && _selected != null:
		return _modifier_drop(drag, slot)
	return null

func _return_item(source: DNDSlot) -> Transfer:
	var pos := source.slot_pos
	if source.holder is ElementarySpellHolder:
		var transfer := Transfer.new(_sb.remove_spell.bind(pos.x, pos.y))
		transfer.refund_spell(source.holder)
		return transfer
	var transfer := Transfer.new(_sb.remove_modifier.bind(_selected_pos.x, _selected_pos.y, pos.y))
	transfer.edits_selected_modifiers = true
	transfer.change(source.item.id, 1)
	return transfer

func _spell_drop(drag: DNDItem.Drag, target: DNDSlot) -> Transfer:
	var to := target.slot_pos
	if drag.holder != null:
		var from := (drag.source as DNDSlot).slot_pos
		if target.holder != null:
			return Transfer.new(_sb.swap_spells.bind(from.x, from.y, to.x, to.y))
		var index := to.y - 1 if from.x == to.x else to.y
		if (from.x == to.x && from.y == index) || !_sb.can_move_spell(from.x, from.y, to.x, index):
			return null
		return Transfer.new(_sb.move_spell.bind(from.x, from.y, to.x, index))
	var transfer: Transfer
	if target.holder != null:
		transfer = Transfer.new(_sb.replace_spell.bind(to.x, to.y, drag.item.id))
		transfer.refund_spell(target.holder)
	elif _sb.can_add_spell(to.x):
		transfer = Transfer.new(_sb.add_spell.bind(to.x, drag.item.id))
	else:
		return null
	transfer.change(drag.item.id, -1)
	return transfer

func _modifier_drop(drag: DNDItem.Drag, target: DNDSlot) -> Transfer:
	var layer := _selected_pos.x
	var spell := _selected_pos.y
	var index := target.slot_pos.y
	var transfer: Transfer
	if drag.holder != null:
		var from := (drag.source as DNDSlot).slot_pos.y
		var to := mini(index, _selected.modifiers.size() - 1)
		if from == to || !_sb.can_move_modifier(layer, spell, from, layer, spell, to):
			return null
		transfer = Transfer.new(_sb.move_modifier.bind(layer, spell, from, layer, spell, to))
	elif target.holder != null:
		transfer = Transfer.new(_sb.replace_modifier.bind(layer, spell, index, drag.item.id))
		transfer.change(target.item.id, 1)
		transfer.change(drag.item.id, -1)
	elif _sb.can_add_modifier(layer, spell):
		transfer = Transfer.new(_sb.add_modifier.bind(layer, spell, drag.item.id))
		transfer.change(drag.item.id, -1)
	else:
		return null
	transfer.edits_selected_modifiers = true
	return transfer

## Preview and drop use the same builder operation and net inventory changes.
class Transfer:
	var operation: Callable
	var amounts: Dictionary[int, int] = {}
	var edits_selected_modifiers := false

	func _init(action: Callable) -> void:
		operation = action

	func change(id: int, amount: int) -> void:
		amounts[id] = amounts.get(id, 0) + amount

	func refund_spell(spell: ElementarySpellHolder) -> void:
		change(spell.id, 1)
		for modifier in spell.modifiers:
			change(modifier.id, 1)
