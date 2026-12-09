class_name EnemyCharacter
extends Character

signal health_changed(current: int, maximum: int)
signal stamina_changed(current: float, maximum: float)

@export_category("Зрение")
@export var player: PlayerCharacter
@export var vision_range := 220.0
@export_range(0.0, 180.0) var vision_half_angle := 65.0
@export_flags_2d_physics var obstacle_mask := 1

@export_category("Погоня")
@export_range(0.05, 2.0) var chase_stuck_time := 0.22
@export_range(0.0, 5.0) var chase_memory_duration := 1.2

@export_category("Патруль")
@export_range(-1, 1, 2) var initial_direction := -1
@export var patrol_distance := 75.0
@export_range(0.0, 1.0) var patrol_speed_factor := 0.55
@export var edge_lookahead := 10.0

@export_category("Атака")
@export var attack_range := 24.0
@export var attack_damage := 12
@export var attack_windup := 0.22
@export var attack_cooldown := 0.85
@export var damage_cooldown := 0.35

@export_category("Стамина")
@export var max_stamina := 65.0
@export var stamina_regeneration_delay := 2.0
@export var stamina_regeneration := 16.0

@export_category("Рывок и уворот")
@export var dash_speed := 380.0
@export var dash_duration := 0.12
@export var dash_cooldown := 0.65
@export var dodge_speed := 200.0
@export var dodge_jump_speed := 120.0
@export var dodge_deceleration := 850.0
@export var dodge_duration := 0.26
@export var dodge_cooldown := 0.7

enum MoveState { NORMAL, DASH, DODGE }

var health: int:
	set(value):
		health = clampi(value, 0, max_health)
		health_changed.emit(health, max_health)

var stamina: float:
	set(value):
		stamina = clampf(value, 0.0, max_stamina)
		stamina_changed.emit(stamina, max_stamina)

var facing_direction := -1.0
var sees_player := false

var _patrol_origin: float
var _patrol_direction: float
var _last_seen_x: float
var _chase_memory_remaining := 0.0
var _attack_remaining := 0.0
var _damage_remaining := 0.0
var _hurt_remaining := 0.0
var _stamina_delay_remaining := 0.0
var _dash_remaining := 0.0
var _dodge_remaining := 0.0
var _move_remaining := 0.0
var _move_state := MoveState.NORMAL
var _air_dash_available := true
var _desired_speed := 0.0
var _winding_up := false
var _collision_exclusions: Array[RID]

@onready var _brain: BTPlayer = $BTPlayer
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _base_tint: Color = _sprite.self_modulate


func _init() -> void:
	max_health = 60
	move_speed = 145.0
	acceleration = 1200.0
	deceleration = 1700.0
	jump_speed = 340.0


func _ready() -> void:
	if not is_instance_valid(player):
		player = MissionManager.player
	health = max_health
	stamina = max_stamina
	facing_direction = -1.0 if initial_direction < 0 else 1.0
	_patrol_direction = facing_direction
	_patrol_origin = global_position.x
	_collision_exclusions = [get_rid()]


func _physics_process(delta: float) -> void:
	var gravity := get_gravity()
	if not gravity.is_zero_approx():
		up_direction = -gravity.normalized()
	_update_timers(delta)
	if is_on_floor():
		_air_dash_available = true

	_winding_up = false
	if _move_state == MoveState.NORMAL:
		_desired_speed = 0.0
		_update_perception(delta)
		_brain.update(delta)
		var target_speed := _desired_speed * _surface_speed_multiplier()
		var rate := deceleration if is_zero_approx(target_speed) else acceleration
		velocity.x = move_toward(velocity.x, target_speed, rate * delta)
		if not is_on_floor() or velocity.dot(up_direction) > 0.0:
			velocity += gravity * delta
	elif _move_state == MoveState.DODGE:
		velocity += gravity * delta
		velocity.x = move_toward(velocity.x, 0.0, dodge_deceleration * delta)

	move_and_slide()
	_update_special_move(delta)
	_update_animation()


func can_attack() -> bool:
	return _attack_remaining <= 0.0 and is_on_floor() and _player_in_attack_range()


func wind_up_attack() -> void:
	facing_direction = _direction_to_player()
	_winding_up = true


func attack_player() -> void:
	if can_attack():
		_attack_remaining = attack_cooldown
		player.take_damage(attack_damage)


func has_chase_target() -> bool:
	return sees_player or (_chase_memory_remaining > 0.0 and _has_chase_distance())


func chase_player() -> bool:
	if not _has_chase_distance():
		return false
	facing_direction = signf(_last_seen_x - global_position.x)
	_walk(facing_direction, 1.0)
	return true


func try_chase_jump() -> void:
	# Проверяем препятствие перед телом. У края платформы этот тест свободен.
	var forward := Vector2(facing_direction, 0.0)
	var collision := KinematicCollision2D.new()
	if not test_move(global_transform, forward * edge_lookahead, collision):
		return
	var normal := collision.get_normal()
	if collision.get_collider() == player or normal.dot(forward) >= -0.5:
		return
	if normal.dot(up_direction) < cos(floor_max_angle) and try_jump():
		_desired_speed = facing_direction * move_speed


func _has_chase_distance() -> bool:
	return absf(_last_seen_x - global_position.x) > attack_range * 0.75


func patrol() -> void:
	var endpoint := _patrol_origin + _patrol_direction * patrol_distance
	var reached_end := (endpoint - global_position.x) * _patrol_direction <= 1.0
	if reached_end or not _can_walk(_patrol_direction):
		_patrol_direction *= -1.0
	facing_direction = _patrol_direction
	_walk(_patrol_direction, patrol_speed_factor)


func try_jump() -> bool:
	if not is_on_floor() or _move_state != MoveState.NORMAL or _winding_up:
		return false
	velocity += up_direction * (jump_speed - velocity.dot(up_direction))
	return true


func try_dash() -> bool:
	if not _can_start_special_move(30.0) or _dash_remaining > 0.0:
		return false
	if not is_on_floor() and not _air_dash_available:
		return false
	if is_on_floor() and not _can_walk(facing_direction):
		return false
	_air_dash_available = false
	_spend_stamina(30.0)
	_move_state = MoveState.DASH
	_move_remaining = dash_duration
	velocity = Vector2(facing_direction * dash_speed, 0.0)
	return true


func try_dodge() -> bool:
	if not _can_start_special_move(20.0) or _dodge_remaining > 0.0:
		return false
	if not is_on_floor() or not _can_walk(-facing_direction):
		return false
	_spend_stamina(20.0)
	_move_state = MoveState.DODGE
	_move_remaining = dodge_duration
	velocity = Vector2(-facing_direction * dodge_speed, 0.0) + up_direction * dodge_jump_speed
	return true


func take_damage(amount: int) -> void:
	if amount <= 0 or health <= 0 or _damage_remaining > 0.0:
		return
	_damage_remaining = damage_cooldown
	health -= amount
	if health == 0:
		queue_free()
	else:
		_hurt_remaining = 0.1


func _update_perception(delta: float) -> void:
	sees_player = _can_see_player()
	if sees_player:
		_last_seen_x = player.global_position.x
		_chase_memory_remaining = chase_memory_duration
	elif not is_instance_valid(player) or player.is_queued_for_deletion():
		_chase_memory_remaining = 0.0
	else:
		_chase_memory_remaining = maxf(_chase_memory_remaining - delta, 0.0)


func _can_see_player() -> bool:
	if not is_instance_valid(player) or player.is_queued_for_deletion() or player.health <= 0:
		return false
	var offset := player.global_position - global_position
	if offset.length_squared() > vision_range * vision_range:
		return false
	if not offset.is_zero_approx():
		var sight_dot := Vector2(facing_direction, 0.0).dot(offset.normalized())
		if sight_dot < cos(deg_to_rad(vision_half_angle)):
			return false
	var exclusions := _collision_exclusions.duplicate()
	exclusions.append(player.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(global_position, player.global_position, obstacle_mask, exclusions)
	ray.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _player_in_attack_range() -> bool:
	return sees_player and global_position.distance_squared_to(player.global_position) <= attack_range * attack_range


func _direction_to_player() -> float:
	var offset := player.global_position.x - global_position.x
	return facing_direction if is_zero_approx(offset) else signf(offset)


func _walk(direction: float, speed_factor: float) -> void:
	if _can_walk(direction):
		_desired_speed = direction * move_speed * speed_factor


func _can_walk(direction: float) -> bool:
	if is_on_wall() and get_wall_normal().x * direction < 0.0:
		return false
	if not is_on_floor():
		return true
	var forward_speed := maxf(0.0, velocity.x * direction)
	var braking_distance := forward_speed * forward_speed / (2.0 * maxf(deceleration, 1.0))
	var ahead := global_position + Vector2(direction * (edge_lookahead + braking_distance), 0.0)
	var ray := PhysicsRayQueryParameters2D.create(ahead, ahead - up_direction * 24.0, obstacle_mask, _collision_exclusions)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.dot(up_direction) >= cos(floor_max_angle)


func _surface_speed_multiplier() -> float:
	var multiplier := 1.0
	var found_surface := false
	if not is_on_floor():
		return multiplier
	for index in get_slide_collision_count():
		var collision := get_slide_collision(index)
		if collision.get_normal().dot(up_direction) < cos(floor_max_angle):
			continue
		var tile_layer := collision.get_collider() as TileMapLayer
		if tile_layer == null or tile_layer.tile_set == null:
			continue
		if tile_layer.tile_set.get_custom_data_layer_by_name("speed_mult") < 0:
			continue
		var cell := tile_layer.get_coords_for_body_rid(collision.get_collider_rid())
		var tile_data := tile_layer.get_cell_tile_data(cell)
		if tile_data != null:
			var speed_factor: float = tile_data.get_custom_data("speed_mult")
			multiplier = minf(multiplier, speed_factor) if found_surface else speed_factor
			found_surface = true
	return multiplier


func _can_start_special_move(stamina_cost: float) -> bool:
	return _move_state == MoveState.NORMAL and not _winding_up and stamina >= stamina_cost


func _spend_stamina(amount: float) -> void:
	stamina -= amount
	_stamina_delay_remaining = stamina_regeneration_delay


func _update_timers(delta: float) -> void:
	_attack_remaining = maxf(_attack_remaining - delta, 0.0)
	_damage_remaining = maxf(_damage_remaining - delta, 0.0)
	_hurt_remaining = maxf(_hurt_remaining - delta, 0.0)
	_dash_remaining = maxf(_dash_remaining - delta, 0.0)
	_dodge_remaining = maxf(_dodge_remaining - delta, 0.0)
	_stamina_delay_remaining = maxf(_stamina_delay_remaining - delta, 0.0)
	if _stamina_delay_remaining <= 0.0 and stamina < max_stamina:
		stamina += stamina_regeneration * delta


func _update_special_move(delta: float) -> void:
	if _move_state == MoveState.NORMAL:
		return
	_move_remaining -= delta
	if _move_state == MoveState.DASH:
		if _move_remaining > 0.0 and not is_on_wall():
			return
		_dash_remaining = dash_cooldown
		velocity.x = clampf(velocity.x, -move_speed, move_speed)
	else:
		if _move_remaining > 0.0 and not is_on_floor():
			return
		_dodge_remaining = dodge_cooldown
	_move_state = MoveState.NORMAL


func _update_animation() -> void:
	var animation := &"idle"
	if _winding_up and _sprite.sprite_frames.has_animation(&"attack"):
		animation = &"attack"
	elif not is_on_floor():
		animation = &"jump" if velocity.dot(up_direction) > 0.0 else &"fall"
	elif absf(velocity.x) >= 10.0:
		animation = &"move"
	if _sprite.animation != animation and _sprite.sprite_frames.has_animation(animation):
		_sprite.play(animation)
	_sprite.flip_h = facing_direction < 0.0
	var tint := _base_tint
	if _hurt_remaining > 0.0:
		tint = Color.WHITE
	elif _winding_up:
		tint = Color(1.0, 0.95, 0.48)
	_sprite.self_modulate = tint
