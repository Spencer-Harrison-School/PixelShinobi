class_name Grunt
extends CharacterBody3D
## Shared hit contract: damage, knockback: Vector3, status: Dictionary, source: Node.
## Status keys: burn_dps/burn_duration, soak_duration, slow_amount/slow_duration,
## stun_duration. Statuses refresh duration and retain the stronger magnitude.

signal died(position: Vector3)
signal health_changed(current: float, maximum: float)
signal status_changed(status: StringName, active: bool)
signal attack_landed(target: Node3D, hit: Dictionary)

enum State { APPROACH, WINDUP, LUNGE, RECOVER, HIT_STUN, DEAD }

@export var definition: EnemyDef
@export var profile: GruntProfile = preload("res://data/enemies/grunt_profile.tres")
@export var target: Node3D

var health: float = 0.0
var state: State = State.APPROACH
var _remaining: float = 0.0
var _direction: Vector3 = Vector3.ZERO
var _impulse: Vector3 = Vector3.ZERO
var _attack_hit: bool = false
var _burn_remaining: float = 0.0
var _burn_dps: float = 0.0
var _soak_remaining: float = 0.0
var _slow_remaining: float = 0.0
var _slow_amount: float = 0.0
var _material: StandardMaterial3D

@onready var visual: Node3D = $Visual


func _ready() -> void:
	if definition == null or profile == null:
		push_error("Grunt requires an EnemyDef and GruntProfile")
		queue_free()
		return
	health = maxf(0.0, definition.max_health)
	var body_shape: CapsuleShape3D = $CollisionShape3D.shape.duplicate() as CapsuleShape3D
	body_shape.radius = profile.body_radius
	$CollisionShape3D.shape = body_shape
	_material = StandardMaterial3D.new()
	_material.roughness = 1.0
	$Visual/Body.material_override = _material
	$Visual/Head.material_override = _material
	if target == null:
		target = get_tree().get_first_node_in_group("player") as Node3D
	_update_visual()
	health_changed.emit(health, definition.max_health)


func _physics_process(delta: float) -> void:
	if state == State.DEAD or definition == null:
		return
	_update_statuses(delta)
	if state == State.DEAD:
		return
	var previous_remaining: float = _remaining
	_remaining = maxf(0.0, _remaining - delta)
	var desired: Vector3 = Vector3.ZERO
	match state:
		State.APPROACH:
			if is_instance_valid(target):
				var offset: Vector3 = target.global_position - global_position
				offset.y = 0.0
				if offset.length() <= definition.attack_range:
					_direction = offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
					state = State.WINDUP
					_remaining = maxf(0.0, definition.telegraph_time)
				else:
					desired = offset.normalized() * definition.move_speed * (1.0 - _slow_amount) + _separation()
		State.WINDUP:
			if _remaining <= 0.0:
				state = State.LUNGE
				_remaining = maxf(0.001, definition.attack_active_time)
				_attack_hit = false
		State.LUNGE:
			desired = _direction * profile.lunge_distance / maxf(0.001, definition.attack_active_time) * minf(delta, previous_remaining) / delta
			if previous_remaining <= 0.0:
				desired = Vector3.ZERO
				state = State.RECOVER
				_remaining = maxf(0.0, definition.attack_recovery)
		State.RECOVER, State.HIT_STUN:
			if _remaining <= 0.0:
				state = State.APPROACH
	_impulse = _impulse.move_toward(Vector3.ZERO, profile.knockback_drag * delta)
	velocity.x = desired.x + _impulse.x
	velocity.z = desired.z + _impulse.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - profile.gravity * delta
	move_and_slide()
	if state == State.LUNGE:
		_try_attack()
	_update_visual()


func take_hit(hit: Dictionary) -> void:
	if state == State.DEAD:
		return
	var damage: float = float(hit.get("damage", 0.0))
	if is_finite(damage) and damage > 0.0:
		_damage(damage)
	if state == State.DEAD:
		return
	var knockback: Variant = hit.get("knockback", Vector3.ZERO)
	if knockback is Vector3 and (knockback as Vector3).is_finite():
		_impulse += (knockback as Vector3) * (1.0 - definition.knockback_resistance)
		_impulse.y = 0.0
	var status: Dictionary = hit.get("status", {})
	_apply_status(status)
	if damage > 0.0 or not _impulse.is_zero_approx():
		var hit_remaining: float = _remaining if state == State.HIT_STUN else 0.0
		state = State.HIT_STUN
		_remaining = maxf(hit_remaining, profile.hit_stun_time)
	_update_visual()


func has_status(status: StringName) -> bool:
	match status:
		&"burning": return _burn_remaining > 0.0
		&"soaked": return _soak_remaining > 0.0
		&"slowed": return _slow_remaining > 0.0
		&"stunned": return state == State.HIT_STUN and _remaining > 0.0
	return false


func _damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
	health_changed.emit(health, definition.max_health)
	if health <= 0.0:
		state = State.DEAD
		remove_from_group("enemies")
		died.emit(global_position)
		queue_free()


func _apply_status(status: Dictionary) -> void:
	var burn_duration: float = maxf(0.0, float(status.get("burn_duration", 0.0)))
	if burn_duration > 0.0:
		if _burn_remaining <= 0.0:
			status_changed.emit(&"burning", true)
		_burn_remaining = maxf(_burn_remaining, burn_duration)
		_burn_dps = maxf(_burn_dps, float(status.get("burn_dps", 0.0)))
	var soak_duration: float = maxf(0.0, float(status.get("soak_duration", 0.0)))
	if soak_duration > 0.0:
		if _soak_remaining <= 0.0:
			status_changed.emit(&"soaked", true)
		_soak_remaining = maxf(_soak_remaining, soak_duration)
	var slow_duration: float = maxf(0.0, float(status.get("slow_duration", 0.0)))
	if slow_duration > 0.0:
		_slow_remaining = maxf(_slow_remaining, slow_duration)
		_slow_amount = maxf(_slow_amount, clampf(float(status.get("slow_amount", 0.0)), 0.0, 1.0))
	var stun_duration: float = maxf(0.0, float(status.get("stun_duration", 0.0)))
	if stun_duration > 0.0:
		_remaining = maxf(_remaining if state == State.HIT_STUN else 0.0, stun_duration)
		state = State.HIT_STUN


func _update_statuses(delta: float) -> void:
	if _burn_remaining > 0.0:
		_damage(_burn_dps * minf(delta, _burn_remaining))
		_burn_remaining = maxf(0.0, _burn_remaining - delta)
		if _burn_remaining <= 0.0:
			_burn_dps = 0.0
			status_changed.emit(&"burning", false)
	if _soak_remaining > 0.0:
		_soak_remaining = maxf(0.0, _soak_remaining - delta)
		if _soak_remaining <= 0.0:
			status_changed.emit(&"soaked", false)
	if _slow_remaining > 0.0:
		_slow_remaining = maxf(0.0, _slow_remaining - delta)
		if _slow_remaining <= 0.0:
			_slow_amount = 0.0


func _separation() -> Vector3:
	var steer: Vector3 = Vector3.ZERO
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not node is Node3D:
			continue
		var offset: Vector3 = global_position - (node as Node3D).global_position
		offset.y = 0.0
		var distance: float = offset.length()
		if distance > 0.001 and distance < profile.separation_radius:
			steer += offset / distance * (1.0 - distance / profile.separation_radius)
	return steer.limit_length() * profile.separation_strength


func _try_attack() -> void:
	if _attack_hit or not is_instance_valid(target):
		return
	var offset: Vector3 = target.global_position - global_position
	offset.y = 0.0
	if offset.length() > profile.hit_radius:
		return
	_attack_hit = true
	if target.has_method("is_invulnerable") and target.call("is_invulnerable"):
		return
	var hit: Dictionary = {"damage": definition.attack_damage, "knockback": Vector3.ZERO,
		"status": {}, "source": self}
	attack_landed.emit(target, hit)
	if target.has_method("take_hit"):
		target.call("take_hit", hit)


func _update_visual() -> void:
	if _material == null:
		return
	_material.albedo_color = profile.body_color
	if has_status(&"burning"):
		_material.albedo_color = profile.burn_color
	elif has_status(&"soaked"):
		_material.albedo_color = profile.soaked_color
	visual.rotation.x = 0.0
	if state == State.WINDUP:
		_material.albedo_color = profile.telegraph_color
		visual.rotation.x = deg_to_rad(-profile.windup_lean_degrees)
	elif state == State.LUNGE:
		_material.albedo_color = profile.attack_color
	if not _direction.is_zero_approx() and state in [State.WINDUP, State.LUNGE]:
		rotation.y = atan2(_direction.x, _direction.z)
