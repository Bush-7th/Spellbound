@tool
extends EditorScript

const SPELL_DIR := "res://scripts/magic/spells"
const MODIFIER_DIR := "res://scripts/magic/modifiers"
const IDS_PATH := "res://scripts/magic/util/item_ids.gd"
const Validator := preload("res://addons/spell_validator/spell_validator.gd")

func _run() -> void:
	var result := refresh(ItemRegistry.DEFAULT_PATH, IDS_PATH, SPELL_DIR, MODIFIER_DIR)
	if result != OK:
		push_error("Could not update item registry: %s" % error_string(result))

## Compare persistent script UIDs. Keep the cached registry and its edited resources alive.
static func refresh(path: String, constants_path: String, spell_dir: String, modifier_dir: String) -> Error:
	var exists := FileAccess.file_exists(path)
	var registry := (load(path) as ItemRegistry) if exists else ItemRegistry.new()
	if registry == null:
		return ERR_FILE_CORRUPT

	var spells := registry.spells.duplicate()
	var modifiers := registry.modifiers.duplicate()
	var discovery := Discovery.new()
	var result := discovery.collect(spell_dir, ItemRegistry.Kind.SPELL, spells)
	if result != OK:
		return result
	result = discovery.collect(modifier_dir, ItemRegistry.Kind.MODIFIER, modifiers)
	if result != OK:
		return result

	var source := discovery.constants_source()
	var write_constants := !FileAccess.file_exists(constants_path) || FileAccess.get_file_as_string(constants_path) != source
	var added := spells.size() != registry.spells.size() || modifiers.size() != registry.modifiers.size()
	if exists && !added && !write_constants:
		return OK
	if write_constants:
		result = _prepare_constants(constants_path, source)
		if result != OK:
			return result

	var old_spells := registry.spells
	var old_modifiers := registry.modifiers
	registry.spells = spells
	registry.modifiers = modifiers
	result = ResourceSaver.save(registry, path, ResourceSaver.FLAG_CHANGE_PATH)
	if result == OK && write_constants:
		result = DirAccess.rename_absolute(constants_path + ".tmp", constants_path)
		if result != OK:
			# Restore the last published definitions if the constants cannot be installed.
			registry.spells = old_spells
			registry.modifiers = old_modifiers
			var rollback := ResourceSaver.save(registry, path) if exists else DirAccess.remove_absolute(path)
			if rollback != OK:
				push_error("Could not restore registry %s: %s" % [path, error_string(rollback)])
	if result != OK:
		registry.spells = old_spells
		registry.modifiers = old_modifiers
		if write_constants:
			DirAccess.remove_absolute(constants_path + ".tmp")
		return result

	registry.emit_changed()
	registry.notify_property_list_changed()
	if write_constants && Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(constants_path)
		var cached := ResourceLoader.get_cached_ref(constants_path) as GDScript
		if cached != null:
			cached.source_code = source
			return cached.reload(true)
	return OK

static func _prepare_constants(path: String, source: String) -> Error:
	# Validate declarations, including built-in name conflicts, before publishing.
	var declarations := GDScript.new()
	declarations.source_code = source.replace("class_name ItemIds extends RefCounted", "extends RefCounted")
	if declarations.reload() != OK:
		return ERR_INVALID_DATA
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	return OK if file.store_string(source) else ERR_FILE_CANT_WRITE

class Discovery:
	var _uids: Dictionary[int, int] = {}
	var _ids: Dictionary[int, bool] = {}
	var _names: Dictionary[StringName, int] = {}

	func collect(folder: String, kind: ItemRegistry.Kind, entries: Array) -> Error:
		for entry: StaticItemData in entries:
			if entry == null || entry.implementation == null || ItemRegistry.kind_of(entry.id) != kind:
				push_error("Invalid item definition in %s" % folder)
				return ERR_INVALID_DATA
			if !_record(entry, ResourceLoader.get_resource_uid(entry.implementation.resource_path)):
				return ERR_INVALID_DATA
		var dir := DirAccess.open(folder)
		if dir == null:
			return DirAccess.get_open_error()
		for file in dir.get_files():
			if file.get_extension() != "gd":
				continue
			var path := folder.path_join(file)
			var uid := ResourceLoader.get_resource_uid(path)
			if _uids.has(uid):
				if ItemRegistry.kind_of(_uids[uid]) != kind:
					push_error("Script appears under the wrong item type: " + path)
					return ERR_INVALID_DATA
				continue
			var script := load(path) as Script
			if script == null:
				return ERR_FILE_CORRUPT
			var errors := Validator.validation_errors(script) if kind == ItemRegistry.Kind.SPELL else Validator.modifier_validation_errors(script)
			if !errors.is_empty():
				push_error("%s: %s" % [path, ", ".join(errors)])
				return ERR_INVALID_DATA
			var id := _allocate_id(kind, _ids, randi)
			var entry: StaticItemData
			if kind == ItemRegistry.Kind.SPELL:
				entry = StaticSpellData.create(script, id)
			else:
				entry = StaticModifierData.create(script, id)
			entry.constant_name = file.get_basename().to_snake_case().to_upper()
			if !_record(entry, uid):
				return ERR_INVALID_DATA
			entries.append(entry)
		return OK

	func _record(entry: StaticItemData, uid: int) -> bool:
		var symbol := String(entry.constant_name)
		if uid == ResourceUID.INVALID_ID || _uids.has(uid) || _ids.has(entry.id) || _names.has(entry.constant_name) || !symbol.is_valid_ascii_identifier() || symbol != symbol.to_upper():
			push_error("Invalid or duplicate registry entry '%s' (%s, ID %d)" % [symbol, entry.implementation.resource_path, entry.id])
			return false
		_uids[uid] = entry.id
		_names[entry.constant_name] = entry.id
		_ids[entry.id] = true
		return true

	func constants_source() -> String:
		var symbols := PackedStringArray(_names.keys())
		symbols.sort()
		var source := "# Generated by make_registry.gd. Edit symbolic names on item definitions.\nclass_name ItemIds extends RefCounted\n"
		for symbol in symbols:
			source += "\nconst %s: int = 0x%012x\n" % [symbol, _names[symbol]]
		return source

	static func _allocate_id(kind: int, used: Dictionary[int, bool], random_local_id: Callable) -> int:
		var id := ItemRegistry.pack_id(kind, random_local_id.call())
		while used.has(id):
			id = ItemRegistry.pack_id(kind, random_local_id.call())
		return id
