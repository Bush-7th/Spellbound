class_name WaterBall extends RigidBody2D

const Profile := preload("res://scripts/magic/entities/waterball_profile.gd")
const BASE_DAMAGE := 15

@onready var _hsm: LimboHSM = $HSM
@onready var _visual: Polygon2D = $Visual
@onready var _collider: CollisionShape2D = $Collider
@onready var _particles_create: GPUParticles2D = $Create
@onready var _particles_destroy: GPUParticles2D = $Destroy
@onready var _timer: Timer = $Timer

signal collided
signal completed(failed: bool)

var completion_status := EvaluationStatus.new()

var target: Target
var force_scale: float = 200.0
var speed_scale: float = 1.0
var projectile_size: float = 10.0
var damage := BASE_DAMAGE
var profile: Profile = preload("res://scenes/projectiles/waterball_profiles/ball.tres")
@export var follow_time_limit: float = 1
@export var existence_time_limit: float = 1

var _follow_state: LimboState
var _existence_state: LimboState

func _ready() -> void:
	assert(profile != null and profile.collision_shape != null and profile.polygon.size() >= 3, "Projectile geometry required")
	assert(projectile_size > 0.0, "Projectile size must be positive")
	var resize := Transform2D(0.0, Vector2.ONE * projectile_size, 0.0, Vector2.ZERO)
	_visual.polygon = resize * profile.polygon
	_collider.shape = profile.collision_shape
	_collider.transform = resize * Transform2D(profile.collision_rotation, Vector2.ZERO)
	_hsm.update_mode = LimboHSM.PHYSICS
	_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_init_state_machine()

func _init_state_machine() -> void:
	var creation_state := LimboState.new().named("Creation") \
		.call_on_enter(_create).call_on_update(_process_creation)
	_follow_state = LimboState.new().named("Follow") \
		.call_on_enter(_start_follow).call_on_update(_process_follow_existence)
	_existence_state = LimboState.new().named("Existence") \
		.call_on_enter(_start_existence).call_on_update(_process_follow_existence)
	var destruction_state := LimboState.new().named("Destruction") \
		.call_on_enter(_destroy)
	
	_hsm.add_child(creation_state)
	_hsm.add_child(_follow_state)
	_hsm.add_child(_existence_state)
	_hsm.add_child(destruction_state)
	
	_hsm.add_transition(creation_state, _follow_state, &"created")
	_hsm.add_transition(_follow_state, _existence_state, &"follow_timeout")
	_hsm.add_transition(_follow_state, destruction_state, &"destroy")
	_hsm.add_transition(_existence_state, destruction_state, &"destroy")
	
	collided.connect(func(): _hsm.dispatch(&"destroy"))
	
	_hsm.initialize(self)

func eval() -> void:
	_hsm.set_active(true)
	_hsm.restart()

func _start_follow() -> void:
	gravity_scale = 0
	freeze = false
	_visual.scale = Vector2.ONE
	linear_velocity = Vector2.from_angle(global_rotation) * profile.launch_speed * speed_scale
	
	_timer.start(follow_time_limit)
	_timer.timeout.connect(
		func(): _hsm.dispatch(&"follow_timeout"),
		ConnectFlags.CONNECT_ONE_SHOT
	)

func _start_existence() -> void:
	gravity_scale = 1
	
	_timer.start(existence_time_limit)
	_timer.timeout.connect(
		func(): _hsm.dispatch(&"destroy"),
		ConnectFlags.CONNECT_ONE_SHOT
	)

func _create() -> void:
	freeze = true
	_visual.scale = Vector2.ONE / 1000
	
	_particles_create.restart()
	_timer.start(profile.creation_time if profile.creation_time > 0.0 else _particles_create.lifetime)
	_timer.timeout.connect(
		func(): _hsm.dispatch(&"created"),
		ConnectFlags.CONNECT_ONE_SHOT
	)

func _process_creation(delta: float) -> void:
	_visual.scale = Vector2.ONE * (1.0 - _timer.time_left / _timer.wait_time)
	var direction := _direction_to_target(global_position)
	if profile.turn_speed > 0.0 and not direction.is_zero_approx():
		global_rotation = rotate_toward(global_rotation, direction.angle(), profile.turn_speed * delta)

func _process_follow_existence(_delta: float) -> void:
	var bodies := get_colliding_bodies()
	if not bodies.is_empty():
		for body in bodies:
			if body.has_method(&"take_damage"):
				body.call(&"take_damage", damage)
				break
		_complete(false, EvaluationStatus.SpatialResult.new(global_position, linear_velocity))
		gravity_scale = 1
		collided.emit()
		return

	if linear_velocity.is_zero_approx():
		return
	if profile.turn_speed > 0.0:
		global_rotation = linear_velocity.angle()
	else:
		_visual.global_rotation = linear_velocity.angle()
	_visual.scale.x = 1.0 + clampf(linear_velocity.length(), 0.0, profile.stretch)

func _direction_to_target(origin: Vector2) -> Vector2:
	if not is_instance_valid(target):
		return Vector2.ZERO
	var destination := target.get_position()
	return origin.direction_to(destination) if destination.is_finite() else Vector2.ZERO

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var active := _hsm.get_active_state()
	if active == null or (active != _follow_state and active != _existence_state):
		return
	var direction := _direction_to_target(state.transform.origin)
	if direction.is_zero_approx():
		return
	if profile.turn_speed > 0.0:
		var angle := rotate_toward(state.linear_velocity.angle(), direction.angle(), profile.turn_speed * state.step)
		state.linear_velocity = Vector2.from_angle(angle) * state.linear_velocity.length()
	else:
		state.apply_central_force(direction * force_scale * speed_scale)

func _complete(failed: bool, result: EvaluationStatus.SpatialResult = null) -> void:
	if completion_status.has_completed:
		return
	completion_status.complete(failed, result)
	completed.emit(failed)

func _exit_tree() -> void:
	_complete(true)

func _destroy() -> void:
	# A hit resolved success before dispatching destruction; timeouts resolve failure.
	_complete(true)
	_visual.hide()
	collision_layer = 0
	collision_mask = 0
	freeze = true
	var previous_state := _hsm.get_previous_active_state()
	if previous_state != null && previous_state.name == &"Follow":
		_particles_destroy.rotation = linear_velocity.rotated(PI).angle()
	else:
		_particles_destroy.rotation = lerp_angle(linear_velocity.angle(), get_gravity().angle(), 0.3)
	_particles_destroy.reset_physics_interpolation()
	_particles_destroy.restart()
	await _particles_destroy.finished
	
	# TODO: object pooling (?; benchmark)
	queue_free()
