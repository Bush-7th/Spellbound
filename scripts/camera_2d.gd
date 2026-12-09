class_name GameCamera
extends Camera2D

@export var player: PlayerCharacter
@export var default_director: CameraDirector

@export var resolution: Vector2 = Vector2(480, 270)

@export_group("Следование")
@export var follow_speed: float = 16.0
@export var vertical_follow_speed: float = 10.0
@export var vertical_offset: float = -30.0

@export_group("Зона перетягивания")
# Камера меняет цель, когда игрок выходит за край зоны.
@export var dead_zone_size: Vector2 = Vector2(96.0, 110.0)

@export_group("Взгляд вперёд")
## Опережение при полной скорости. Ноль отключает взгляд вперёд.
@export var look_ahead_distance: float = 20.0
@export var look_ahead_speed: float = 4.0
## По X — доля скорости, по Y — доля опережения.
@export var look_ahead_curve: Curve

@export_group("Взгляд вниз при падении")
@export var fall_look_distance: float = 60.0
@export var fall_speed_threshold: float = 500.0
@export var fall_look_speed: float = 3.0

@export_group("Переходы и фокус")
@export var transition_duration: float = 1.5
@export var focus_blend_time: float = 0.8

var _anchor: Vector2 = Vector2.ZERO
var _camera_velocity: Vector2 = Vector2.ZERO
var _look_ahead: float = 0.0
var _look_ahead_target: float = 0.0
var _look_down: float = 0.0

var _focus_target: Node2D = null
var _focus_progress: float = 0.0
var _focus_weight: float = 0.0
var _desired_focus_weight: float = 0.0

var _active_director: CameraDirector = null
var _director_requests: Dictionary = {}

var _transition_elapsed: float = 0.0
var _transitioning: bool = false
var _initialized: bool = false


func _ready() -> void:
	position_smoothing_enabled = false
	limit_smoothed = false

	drag_horizontal_enabled = false
	drag_vertical_enabled = false

	offset = Vector2.ZERO
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	ignore_rotation = true

	limit_left = -10000000
	limit_top = -10000000
	limit_right = 10000000
	limit_bottom = 10000000

	zoom = get_viewport().get_visible_rect().size / resolution

	enabled = true
	make_current()


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	var anchor_target: Vector2 = (
		player.global_position
		+ Vector2(0.0, vertical_offset)
	)

	if not _initialized:
		_anchor = anchor_target

	var real_velocity: Vector2 = player.get_real_velocity()
	var previous_anchor_x: float = _anchor.x
	_update_dead_zone(anchor_target)
	_update_look_ahead(real_velocity.x, _anchor.x != previous_anchor_x, delta)
	_update_look_down(real_velocity.y, delta)
	_update_focus(delta)

	var director: CameraDirector = _select_director()
	if _initialized and director != _active_director:
		_active_director = director
		_transition_elapsed = 0.0
		_transitioning = true

	var prediction: float = 0.0
	if _initialized and not _transitioning:
		prediction = _get_follow_prediction(real_velocity.x, anchor_target.x - _anchor.x, delta)
	var goal: Vector2 = _get_goal(director, prediction)

	if not _initialized:
		_initialized = true
		_active_director = director
		global_position = goal
		return

	_follow(goal, delta)


func snap_to_player() -> void:
	_anchor = player.global_position + Vector2(0.0, vertical_offset)
	_camera_velocity = Vector2.ZERO
	_look_ahead = 0.0
	_look_ahead_target = 0.0
	_look_down = 0.0
	_focus_target = null
	_focus_progress = 0.0
	_focus_weight = 0.0
	_desired_focus_weight = 0.0
	_director_requests.clear()
	_active_director = default_director
	_transitioning = false
	_initialized = true
	global_position = _constrain_position(_anchor, _active_director)
	reset_physics_interpolation()
	force_update_scroll()


func _smoothing(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)


func _smootherstep(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _get_goal(director: CameraDirector, prediction: float) -> Vector2:
	var base: Vector2 = _anchor + Vector2(_look_ahead + prediction, _look_down)
	base = _constrain_position(base, director)

	# Фокус смешивается с уже ограниченной позицией

	if _focus_target != null:
		return base.lerp(_focus_target.global_position, _focus_weight)

	return base


func _update_dead_zone(target: Vector2) -> void:
	var half: Vector2 = dead_zone_size * 0.5
	var difference: Vector2 = target - _anchor

	_anchor.x += difference.x - clampf(difference.x, -half.x, half.x)
	_anchor.y += difference.y - clampf(difference.y, -half.y, half.y)


func _follow(goal: Vector2, delta: float) -> void:
	var response := Vector2(follow_speed, vertical_follow_speed)
	if _transitioning:
		var duration: float = maxf(transition_duration, 0.001)
		_transition_elapsed += delta
		var progress: float = _transition_elapsed / duration
		var transition_response: Vector2 = Vector2.ONE * (6.0 / duration)
		response = transition_response.lerp(response, smoothstep(0.65, 1.0, progress))
		_transitioning = progress < 1.0

	# Критическое демпфирование сохраняет текущую скорость при смене цели.
	var displacement: Vector2 = global_position - goal
	var impulse: Vector2 = (_camera_velocity + displacement * response) * delta
	var damping := Vector2(exp(-response.x * delta), exp(-response.y * delta))
	_camera_velocity = (_camera_velocity - impulse * response) * damping
	global_position = goal + (displacement + impulse) * damping


func _update_look_ahead(velocity_x: float, anchor_moved: bool, delta: float) -> void:
	if look_ahead_distance <= 0.0:
		_look_ahead_target = 0.0
		_look_ahead = 0.0
		return

	# Запоминаем цель до следующего сдвига зоны, включая разворот внутри неё.
	if anchor_moved:
		var speed_ratio: float = clampf(absf(velocity_x) / maxf(player.move_speed, 1.0), 0.0, 1.0)
		var weight: float = speed_ratio
		if look_ahead_curve != null:
			weight = look_ahead_curve.sample_baked(speed_ratio)
		# Компенсируем полуширину зоны, чтобы опережение считалось от игрока.
		var lead: float = look_ahead_distance * weight
		_look_ahead_target = signf(velocity_x) * (dead_zone_size.x * 0.5 + lead)

	_look_ahead = lerpf(_look_ahead, _look_ahead_target, _smoothing(look_ahead_speed, delta))


func _get_follow_prediction(velocity_x: float, anchor_offset_x: float, delta: float) -> float:
	if follow_speed <= 0.0 or delta <= 0.0 or velocity_x * _look_ahead_target <= 0.0:
		return 0.0

	# Проверяем край зоны и в кадрах, между которыми физика не обновлялась.
	var edge: float = signf(velocity_x) * dead_zone_size.x * 0.5
	if not is_equal_approx(anchor_offset_x, edge):
		return 0.0

	# Упреждение компенсирует задержку критически демпфированного _follow.
	var response_step: float = follow_speed * delta
	if response_step < 0.001:
		return velocity_x * (2.0 / follow_speed - delta * 0.5)
	var decay: float = exp(-response_step)
	var weight: float = 1.0 - decay
	return velocity_x * delta * decay * (weight + response_step) / (weight * weight)


func _update_look_down(velocity_y: float, delta: float) -> void:
	var threshold: float = maxf(fall_speed_threshold, 1.0)
	var fall_weight: float = smoothstep(threshold, threshold * 1.6, velocity_y)
	_look_down = lerpf(_look_down, fall_look_distance * fall_weight, _smoothing(fall_look_speed, delta))


func _update_focus(delta: float) -> void:
	if not is_instance_valid(_focus_target):
		_focus_target = null
		_desired_focus_weight = 0.0

	var step: float = delta / maxf(focus_blend_time, 0.001)

	_focus_progress = move_toward(
		_focus_progress,
		_desired_focus_weight,
		step
	)

	_focus_weight = _smootherstep(_focus_progress)

	if _desired_focus_weight == 0.0 and _focus_progress == 0.0:
		_focus_target = null


func _constrain_position(
	point: Vector2,
	director: CameraDirector
) -> Vector2:
	if not is_instance_valid(director):
		return point

	var rect: Rect2 = director.get_world_bounds()
	var half_screen: Vector2 = get_viewport_rect().size / zoom * 0.5

	var min_position: Vector2 = rect.position + half_screen
	var max_position: Vector2 = rect.end - half_screen
	var center: Vector2 = rect.get_center()

	return Vector2(
		_clamp_axis(point.x, min_position.x, max_position.x, center.x),
		_clamp_axis(point.y, min_position.y, max_position.y, center.y)
	)


func _clamp_axis(
	value: float,
	min_value: float,
	max_value: float,
	center: float
) -> float:
	if min_value <= max_value:
		return clampf(value, min_value, max_value)

	return center


func enter_director_zone(
	source: Node,
	director: CameraDirector,
	priority: int
) -> void:
	if not is_instance_valid(source):
		return

	if not is_instance_valid(director):
		return

	_director_requests[source] = {
		"director": director,
		"priority": priority
	}


func exit_director_zone(source: Node) -> void:
	_director_requests.erase(source)


func _select_director() -> CameraDirector:
	var selected: CameraDirector = default_director
	var best_priority: float = -INF

	for source in _director_requests.keys():
		if not is_instance_valid(source):
			_director_requests.erase(source)
			continue

		var request: Dictionary = _director_requests[source]
		var director: CameraDirector = request["director"] as CameraDirector

		if not is_instance_valid(director):
			continue

		var priority: int = request["priority"]

		if priority > best_priority:
			best_priority = priority
			selected = director

	return selected


func set_focus(target: Node2D, weight: float = 1.0) -> void:
	if not is_instance_valid(target):
		return

	_focus_target = target
	_desired_focus_weight = clampf(weight, 0.0, 1.0)


func clear_focus(target_to_clear: Node2D = null) -> void:
	if target_to_clear == null or _focus_target == target_to_clear:
		_desired_focus_weight = 0.0
