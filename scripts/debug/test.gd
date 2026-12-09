extends CharacterBody2D

var selector := NearestTargetSelector.new()
var out: Array[Target] = []

const LevelModifiers := preload("res://scripts/debug/waterball_level_modifiers.gd")
const LEVEL_VARIANTS := {
	SpellTypes.Attribute.PROJECTILE_COUNT: [LevelModifiers.Count2, LevelModifiers.Count3],
	SpellTypes.Attribute.PROJECTILE_SPEED_SCALE: [LevelModifiers.Speed2, LevelModifiers.Speed3],
	SpellTypes.Attribute.PROJECTILE_SIZE: [LevelModifiers.Size2, LevelModifiers.Size3],
}

const ATTRIBUTE_ACTIONS: Dictionary[StringName, SpellTypes.Attribute] = {
	&"waterball_count_level": SpellTypes.Attribute.PROJECTILE_COUNT,
	&"waterball_speed_level": SpellTypes.Attribute.PROJECTILE_SPEED_SCALE,
	&"waterball_size_level": SpellTypes.Attribute.PROJECTILE_SIZE,
}

var _builder: SpellBuilder
var _level_ids: Dictionary[SpellTypes.Attribute, PackedInt64Array] = {}
var _spell: Spell
var _levels: Dictionary[SpellTypes.Attribute, int] = {
	SpellTypes.Attribute.PROJECTILE_COUNT: 1,
	SpellTypes.Attribute.PROJECTILE_SPEED_SCALE: 1,
	SpellTypes.Attribute.PROJECTILE_SIZE: 1,
}
var _use_cone := false
@onready var _mode_label: Label = %WaterballMode
@onready var _target_region: Node2D = $TargetSelectorShape
@onready var _spawn_region: Node2D = $SpawnSelectorShape
@onready var _close_region: CollisionShape2D = $CloseSpawnSelectorShape/Shape

var _facing_dir: Vector2 = Vector2.RIGHT
var _normal_speed: float = 100

func _init() -> void:
	var registry := ItemRegistry.new()
	var catalog := ItemRegistry.get_default()
	registry.spells = catalog.spells
	var modifiers := catalog.modifiers.duplicate()
	var local_id := 0
	for attribute: SpellTypes.Attribute in LEVEL_VARIANTS:
		var ids := PackedInt64Array()
		for script: Script in LEVEL_VARIANTS[attribute]:
			var id := ItemRegistry.pack_id(ItemRegistry.Kind.MODIFIER, local_id)
			while catalog.has(id):
				local_id += 1
				id = ItemRegistry.pack_id(ItemRegistry.Kind.MODIFIER, local_id)
			modifiers.append(StaticModifierData.create(script, id))
			ids.append(id)
			local_id += 1
		_level_ids[attribute] = ids
	registry.modifiers = modifiers
	_builder = SpellBuilder.new(null, registry)
	_builder.add_layer()
	_builder.add_spell(0, ItemIds.WATERBALL)
	_compile_waterball()


func _ready() -> void:
	_update_spell_label()


func _compile_waterball() -> void:
	var modifiers := PackedInt64Array()
	if _use_cone:
		modifiers.append(ItemIds.WATERBALL_CONE)
	for attribute in _levels:
		var level := _levels[attribute]
		if level > 1:
			modifiers.append(_level_ids[attribute][level - 2])
	var accepted := _builder.set_modifiers(0, 0, modifiers)
	assert(accepted, "Waterball controls exceeded the modifier limit")
	_spell = _builder.finalize()
	assert(_spell != null, str(_builder.errors))


func get_free_space_region(kind: SpellTypes.SpawnRegion, anchor: Vector2, direction: Vector2, clearance: float, count: int) -> CollisionShape2D:
	if kind == SpellTypes.SpawnRegion.CLOSE:
		var rectangle := _close_region.shape as RectangleShape2D
		rectangle.size.y = 8.0 + clearance * 2.2 * (count - 1)
		_close_region.global_transform = Transform2D(direction.angle(), anchor + direction * (20.0 + clearance))
		return _close_region
	assert(kind == SpellTypes.SpawnRegion.STANDARD, "Unsupported spawn region")
	return $SpawnSelectorShape/Shape


func _update_spell_label() -> void:
	var mode := "Cone" if _use_cone else "Waterball"
	_mode_label.text = "%s  |  Q: Switch form  |  LMB: Cast\n1: Count x%d  |  2: Speed x%d  |  3: Size x%d" % [
		mode,
		_levels[SpellTypes.Attribute.PROJECTILE_COUNT],
		_levels[SpellTypes.Attribute.PROJECTILE_SPEED_SCALE],
		_levels[SpellTypes.Attribute.PROJECTILE_SIZE],
	]

var _cast_ctx := CastContext.new()
func _physics_process(_delta: float) -> void:
	var configuration_changed := Input.is_action_just_pressed(&"switch_waterball_form")
	if configuration_changed:
		_use_cone = not _use_cone
	for action in ATTRIBUTE_ACTIONS:
		if Input.is_action_just_pressed(action):
			var attribute := ATTRIBUTE_ACTIONS[action]
			_levels[attribute] = _levels[attribute] % 3 + 1
			configuration_changed = true
	if configuration_changed:
		_compile_waterball()
		_update_spell_label()
	velocity.x = Input.get_axis(&"move_left", &"move_right")
	velocity.y = Input.get_axis(&"look_up", &"look_down")
	velocity = velocity.normalized() * (130.0 if Input.is_action_pressed("speed_up") else _normal_speed)
	move_and_slide()
	
	var real_velocity := get_real_velocity()
	if real_velocity.length() > 1:
		_facing_dir = real_velocity.normalized()
		_target_region.global_rotation = _facing_dir.angle()
		_spawn_region.global_rotation = _facing_dir.angle()
	if Input.is_action_just_pressed(&"trigger_primary"):
		_cast_ctx.init(
			self,
			self.global_position,
			_facing_dir * (_normal_speed + real_velocity.length()) / 2,
			10
		)
		_spell.eval(_cast_ctx)
		_cast_ctx.reset()
