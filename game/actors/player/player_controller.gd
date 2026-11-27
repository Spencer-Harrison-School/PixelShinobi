class_name PlayerController
extends CharacterBody3D
## Unsnapped simulation body. Visuals face aim; movement has its own heading.

signal dash_started
signal dash_finished

@export var move_speed: float = 6.0
@export var acceleration: float = 35.0
@export var gravity: float = 24.0
@export var aim_deadzone: float = 0.2
@export var dash_distance: float = 4.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 0.5
@export var dash_invulnerability_window: float = 0.12

var heading: Vector3 = Vector3.ZERO
var aim: Vector3 = Vector3.FORWARD
var is_dashing: bool = false
var _dash_remaining: float = 0.0
var _dash_elapsed: float = 0.0
var _cooldown_remaining: float = 0.0
var _dash_direction: Vector3 = Vector3.ZERO
var _mouse_aim_active: bool = true

@onready var visual: Node3D = $Visual


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_aim_active = true
	elif event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if motion.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y] and absf(motion.axis_value) > aim_deadzone:
			_mouse_aim_active = false


func _physics_process(delta: float) -> void:
	var movement: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	heading = Vector3(movement.x, 0.0, movement.y)
	_update_aim()
	_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
	if Input.is_action_just_pressed("dash"):
		start_dash()
	if is_dashing:
		# Scale the final physics step so distance does not depend on frame rate.
		var step_time: float = minf(delta, _dash_remaining)
		var speed: float = dash_distance / maxf(dash_duration, 0.001)
		velocity.x = _dash_direction.x * speed * step_time / delta
		velocity.z = _dash_direction.z * speed * step_time / delta
		_dash_remaining -= step_time
		_dash_elapsed += step_time
	else:
		velocity.x = move_toward(velocity.x, heading.x * move_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, heading.z * move_speed, acceleration * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()
	if is_dashing and _dash_remaining <= 0.0:
		is_dashing = false
		velocity.x = 0.0
		velocity.z = 0.0
		dash_finished.emit()
	visual.rotation.y = atan2(aim.x, aim.z)


func start_dash() -> bool:
	if is_dashing or _cooldown_remaining > 0.0 or dash_duration <= 0.0:
		return false
	_dash_direction = heading.normalized() if not heading.is_zero_approx() else aim
	_dash_remaining = dash_duration
	_dash_elapsed = 0.0
	_cooldown_remaining = dash_duration + dash_cooldown
	is_dashing = true
	dash_started.emit()
	return true


func is_invulnerable() -> bool:
	return is_dashing and _dash_elapsed < dash_invulnerability_window


func _update_aim() -> void:
	var stick: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", aim_deadzone)
	if not _mouse_aim_active:
		if not stick.is_zero_approx():
			aim = Vector3(stick.x, 0.0, stick.y).normalized()
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var ground_plane: Plane = Plane(Vector3.UP, global_position.y)
	var intersection: Variant = ground_plane.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if intersection is Vector3:
		var direction: Vector3 = (intersection as Vector3) - global_position
		direction.y = 0.0
		if not direction.is_zero_approx():
			aim = direction.normalized()
