class_name PlayerCharacter
extends Character

signal health_changed(current: int, maximum: int)
signal stamina_changed(current: float, maximum: float)

const CAST_IMPACT := 10.0
const CAST_IMPULSE := 100.0
const RUN_ANIMATION_THRESHOLD := 0.75
const ATTACK_ANIMATION_DURATION := 0.30
const JUMP_ANIMATION_DURATION := 0.55
const LAND_ANIMATION_DURATION := 0.20

@export var spell_editor: Control
@export var max_stamina: float = 100.0
@export var stamina_regeneration_delay: float = 3.0
@export var stamina_regeneration: float = 20.0
@export var damage_cooldown: float = 0.5

@export_category("Прыжок")
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.12
@export var jumpcut_mult: float = 0.15

@export_category("Рывок")
@export var dash_speed: float = 700.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.40

@export_category("Уклонение")
@export var dodge_speed: float = 320.0
@export var dodge_jump_speed: float = 180.0
@export var dodge_deceleration: float = 1000.0
@export var dodge_duration: float = 0.30
@export var dodge_cooldown: float = 0.45

var health: int:
	set(value):
		health = clampi(value, 0, max_health)
		health_changed.emit(health, max_health)

var stamina: float:
	set(value):
		stamina = clampf(value, 0.0, max_stamina)
		stamina_changed.emit(stamina, max_stamina)

var hurt_animation_timer: float = 0.0
var damage_cooldown_timer: float = 0.0
var stamina_regeneration_timer: float = 0.0
var surface_speed_multiplier: float = 1.0
var air_dash: bool = true

var facing_direction: float = 1.0

var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_direction: float = 1.0

var is_dodging: bool = false
var dodge_timer: float = 0.0
var dodge_cooldown_timer: float = 0.0

var _last_grounded_time: float = -INF
var _input_buffer: InputBuffer = InputBuffer.new([&"jump"])
var _queued_spell_casts: Array[PlayerInventory.SpellSlot] = []

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _forward_spawn_region: Area2D = $SpawnSelectorShape
@onready var _forward_spawn_shape: CollisionShape2D = $SpawnSelectorShape/Shape
@onready var _close_spawn_shape: CollisionShape2D = $CloseSpawnSelectorShape/Shape


func _ready() -> void:
	health = max_health
	stamina = max_stamina
	# Playback settings belong to this player instance.
	sprite.sprite_frames = sprite.sprite_frames.duplicate()
	for animation in [&"attack", &"dash", &"dodge", &"jump", &"land"]:
		if sprite.sprite_frames.has_animation(animation):
			sprite.sprite_frames.set_animation_loop_mode(animation, SpriteFrames.LOOP_NONE)
	sprite.play(_idle_animation())


func _physics_process(delta: float) -> void:
	var cast_spell := _cast_queued_spells()
	var current_time: float = SceneClock.time
	var was_on_floor := is_on_floor()

	up_direction = _get_up_direction()

	_update_timers(delta)
	update_stamina_regeneration(delta)
	_input_buffer.update(current_time)

	var direction := Input.get_axis(&"move_left", &"move_right")

	_try_start_dodge(direction)

	if is_dodging:
		_process_dodge(delta)
		_update_animation(was_on_floor, cast_spell)
		return

	_update_ground_state(current_time)
	_update_surface_speed()

	_try_start_dash()

	if is_dashing:
		_process_dash(delta)
		_update_animation(was_on_floor, cast_spell)
		return

	_apply_gravity(delta)
	_update_horizontal_movement(direction, delta)

	_try_jump(current_time)
	_apply_jump_cut()

	move_and_slide()

	if is_on_floor():
		_try_jump(current_time)

	_update_animation(was_on_floor, cast_spell)


func _unhandled_input(event: InputEvent) -> void:
	if _spell_editor_is_open():
		return
	if event.is_action_pressed(&"trigger_primary"):
		_queued_spell_casts.append(PlayerInventory.SpellSlot.PRIMARY)
	elif event.is_action_pressed(&"trigger_secondary"):
		_queued_spell_casts.append(PlayerInventory.SpellSlot.SECONDARY)
	else:
		return
	get_viewport().set_input_as_handled()


func _spell_editor_is_open() -> bool:
	return is_instance_valid(spell_editor) && spell_editor.is_visible_in_tree()


func _cast_queued_spells() -> bool:
	if _queued_spell_casts.is_empty():
		return false
	var cast_spell := false
	if !_spell_editor_is_open():
		for slot in _queued_spell_casts:
			var spell := PlayerData.get_equipped_spell(slot)
			if spell != null:
				var context := CastContext.new()
				context.init(self, global_position, Vector2(facing_direction * CAST_IMPULSE, 0), CAST_IMPACT)
				spell.eval(context)
				cast_spell = true
	_queued_spell_casts.clear()
	return cast_spell


func get_free_space_region(kind: SpellTypes.SpawnRegion, anchor: Vector2, direction: Vector2, clearance: float, count: int) -> CollisionShape2D:
	if kind == SpellTypes.SpawnRegion.CLOSE:
		var rectangle := _close_spawn_shape.shape as RectangleShape2D
		# Extend the close region upward so a grounded cast can clear floor tiles.
		rectangle.size.y = 8.0 + clearance * (2.0 + 2.2 * (count - 1))
		var center := anchor + up_direction * clearance + direction * (20.0 + clearance)
		_close_spawn_shape.global_transform = Transform2D(direction.angle(), center)
		return _close_spawn_shape
	assert(kind == SpellTypes.SpawnRegion.STANDARD, "Unsupported spawn region")
	_forward_spawn_region.global_transform = Transform2D(direction.angle(), anchor)
	return _forward_spawn_shape


# Гравитация и вертикальная скорость

func teleport_to(world_position: Vector2) -> void:
	global_position = world_position
	# Apply the first kinematic transform immediately so Area2D cannot detect
	# the player at the departure position after a layer swap.
	var body := get_rid()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_KINEMATIC)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, global_transform)
	reset_physics_interpolation()


func _get_up_direction() -> Vector2:
	var gravity: Vector2 = get_gravity()

	if gravity.is_zero_approx():
		return up_direction

	return -gravity.normalized()


# Положительное значение — движение вверх относительно гравитации
func get_upward_speed() -> float:
	return velocity.dot(up_direction)


func _set_upward_speed(speed: float) -> void:
	velocity += up_direction * (speed - get_upward_speed())


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta


func _update_timers(delta: float) -> void:
	dodge_cooldown_timer = maxf(dodge_cooldown_timer - delta, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	hurt_animation_timer = maxf(hurt_animation_timer - delta, 0.0)
	damage_cooldown_timer = maxf(damage_cooldown_timer - delta, 0.0)


func _update_ground_state(current_time: float) -> void:
	if is_on_floor():
		_last_grounded_time = current_time
		air_dash = true


func _update_horizontal_movement(direction: float, delta: float) -> void:
	var target_speed := direction * move_speed * surface_speed_multiplier

	velocity.x = lerpf(
		velocity.x,
		target_speed,
		clampf(20.0 * delta, 0.0, 1.0)
	)

	if direction != 0.0:
		facing_direction = signf(direction)


func _cancel_coyote_jump() -> void:
	_last_grounded_time = -INF


func _cancel_buffered_jump() -> void:
	_input_buffer.clear_action(&"jump")


func _spend_stamina(amount: float) -> void:
	stamina -= amount
	stamina_regeneration_timer = stamina_regeneration_delay


# Прыжок

func _try_jump(current_time: float) -> void:
	var can_jump := (
		is_on_floor()
		or current_time - _last_grounded_time <= coyote_time
	)

	if not can_jump:
		return

	if not _input_buffer.consume(&"jump", jump_buffer_time, current_time):
		return

	_cancel_coyote_jump()
	perform_jump()


func perform_jump() -> void:
	_set_upward_speed(jump_speed)

	if not Input.is_action_pressed(&"jump"):
		_set_upward_speed(get_upward_speed() * jumpcut_mult)


func _apply_jump_cut() -> void:
	if not Input.is_action_just_released(&"jump"):
		return

	var upward_speed: float = get_upward_speed()

	if upward_speed > 0.0:
		_set_upward_speed(upward_speed * jumpcut_mult)


# Рывок

func _try_start_dash() -> void:
	if not Input.is_action_just_pressed(&"dash"):
		return

	if not _can_dash():
		return

	_cancel_coyote_jump()
	_spend_stamina(30.0)
	perform_dash()


func _can_dash() -> bool:
	return (
		not is_dashing
		and not is_dodging
		and dash_cooldown_timer <= 0.0
		and stamina >= 30.0
		and (is_on_floor() or air_dash)
	)


func perform_dash() -> void:
	if not is_on_floor():
		air_dash = false

	is_dashing = true
	dash_timer = dash_duration
	dash_direction = facing_direction

	velocity = Vector2(dash_direction * dash_speed, 0.0)


func _process_dash(delta: float) -> void:
	velocity = Vector2(dash_direction * dash_speed, 0.0)

	move_and_slide()

	dash_timer = maxf(dash_timer - delta, 0.0)

	if dash_timer <= 0.0 or is_on_wall():
		finish_dash()


func finish_dash() -> void:
	is_dashing = false
	dash_timer = 0.0
	dash_cooldown_timer = dash_cooldown

	# Игрок сразу управляет персонажем: скорость рывка
	var run_speed: float = move_speed * surface_speed_multiplier
	velocity.x = clampf(velocity.x, -run_speed, run_speed)


# Уклонение

func _try_start_dodge(direction: float) -> void:
	if not Input.is_action_just_pressed(&"dodge"):
		return

	if not _can_dodge():
		return

	if direction != 0.0:
		facing_direction = signf(direction)

	_cancel_coyote_jump()
	_cancel_buffered_jump()
	_spend_stamina(20.0)
	perform_dodge()


func _can_dodge() -> bool:
	return (
		is_on_floor()
		and not is_dashing
		and not is_dodging
		and dodge_cooldown_timer <= 0.0
		and stamina >= 20.0
	)


func perform_dodge() -> void:
	is_dodging = true
	dodge_timer = dodge_duration

	velocity = Vector2(-facing_direction * dodge_speed, 0.0)
	_set_upward_speed(dodge_jump_speed)


func _process_dodge(delta: float) -> void:
	dodge_timer = maxf(dodge_timer - delta, 0.0)

	velocity += get_gravity() * delta
	velocity.x = move_toward(velocity.x, 0.0, dodge_deceleration * delta)

	move_and_slide()

	if dodge_timer <= 0.0 or is_on_floor():
		finish_dodge()


func finish_dodge() -> void:
	is_dodging = false
	dodge_timer = 0.0
	dodge_cooldown_timer = dodge_cooldown


# Поверхность и анимация

func _update_surface_speed() -> void:
	surface_speed_multiplier = 1.0

	if not is_on_floor():
		return

	var surface_found := false

	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var normal := collision.get_normal()

		if normal.dot(up_direction) < cos(floor_max_angle):
			continue

		var tile_layer := collision.get_collider() as TileMapLayer

		if tile_layer == null:
			continue

		if tile_layer.tile_set == null:
			continue

		if tile_layer.tile_set.get_custom_data_layer_by_name("speed_mult") == -1:
			continue

		var cell := tile_layer.get_coords_for_body_rid(
			collision.get_collider_rid()
		)

		var tile_data := tile_layer.get_cell_tile_data(cell)

		if tile_data == null:
			continue

		var multiplier: float = tile_data.get_custom_data("speed_mult")

		if not surface_found:
			surface_speed_multiplier = multiplier
			surface_found = true
		else:
			surface_speed_multiplier = minf(
				surface_speed_multiplier,
				multiplier
			)


func _update_animation(was_on_floor: bool, cast_spell: bool) -> void:
	sprite.flip_h = facing_direction < 0.0
	if hurt_animation_timer > 0.0:
		return

	var frames := sprite.sprite_frames
	var upward_speed := get_upward_speed()
	var horizontal_speed := absf(velocity.x)
	if is_dodging && frames.has_animation(&"dodge"):
		_play_animation(&"dodge", dodge_duration)
	elif is_dashing && frames.has_animation(&"dash"):
		_play_animation(&"dash", dash_duration)
	elif cast_spell && frames.has_animation(&"attack"):
		_play_animation(&"attack", ATTACK_ANIMATION_DURATION, true)
	elif sprite.animation == &"attack" && sprite.is_playing():
		return
	elif !is_on_floor() || upward_speed > 0.0:
		if upward_speed <= 0.0 && frames.has_animation(&"fall"):
			_play_animation(&"fall")
		else:
			_play_animation(&"jump", JUMP_ANIMATION_DURATION)
	elif !was_on_floor && frames.has_animation(&"land"):
		_play_animation(&"land", LAND_ANIMATION_DURATION, true)
	elif sprite.animation == &"land" && sprite.is_playing():
		return
	elif horizontal_speed < 10.0:
		_play_animation(_idle_animation())
	else:
		var gait := &"run" if horizontal_speed >= move_speed * RUN_ANIMATION_THRESHOLD else &"walk"
		_play_animation(gait if frames.has_animation(gait) else &"move")


func _idle_animation() -> StringName:
	return &"idle" if sprite.sprite_frames.has_animation(&"idle") else &"default"


func _play_animation(animation: StringName, duration: float = 0.0, restart: bool = false) -> void:
	if sprite.animation == animation:
		if !restart:
			return
		sprite.stop()

	var frames := sprite.sprite_frames
	var playback_speed := 1.0
	if duration > 0.0:
		var frame_duration := 0.0
		for index in frames.get_frame_count(animation):
			frame_duration += frames.get_frame_duration(animation, index)
		var frames_per_second := frames.get_animation_speed(animation)
		if frames_per_second > 0.0:
			playback_speed = frame_duration / (frames_per_second * duration)
	sprite.play(animation, playback_speed)


# Здоровье и стамина

func take_damage(amount: int) -> void:
	if amount <= 0 or health <= 0:
		return

	if damage_cooldown_timer > 0.0:
		return

	damage_cooldown_timer = damage_cooldown
	health -= amount

	if health <= 0:
		queue_free()
		return

	if sprite.sprite_frames.has_animation("take_damage"):
		hurt_animation_timer = 0.1
		sprite.play("take_damage")


func update_stamina_regeneration(delta: float) -> void:
	if stamina_regeneration_timer > 0.0:
		stamina_regeneration_timer = maxf(
			stamina_regeneration_timer - delta,
			0.0
		)
		return

	if stamina >= max_stamina:
		return

	stamina += stamina_regeneration * delta
