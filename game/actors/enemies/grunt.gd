class_name Grunt
extends CharacterBody3D
## Takes hits in the shared Hit format (core/combat/hit.gd) and tracks statuses with a
## StatusSet (burning, soaked, slowed, stunned), so jutsu, taijutsu and ground patches all
## reach it through take_hit(). A stun holds the grunt in HIT_STUN for its duration.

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
var statuses := StatusSet.new()
var _material: StylizedMaterial
var time_scale_channel := TimeScaleChannel.new()

@onready var visual: Node3D = $Visual


func _ready() -> void:
	if definition == null or profile == null:
		push_error("Grunt requires an EnemyDef and GruntProfile")
		queue_free()
		return
	health = maxf(0.0, definition.max_health)
	statuses.status_added.connect(func(id: StringName) -> void: status_changed.emit(id, true))
	statuses.status_expired.connect(func(id: StringName) -> void: status_changed.emit(id, false))
	var body_shape: CapsuleShape3D = $CollisionShape3D.shape.duplicate() as CapsuleShape3D
	body_shape.radius = profile.body_radius
	$CollisionShape3D.shape = body_shape
	_material = StylizedMaterial.new()
	_material.roughness = 0.84
	_material.rim_strength = 0.28
	_material.edge_strength = 1.0
	$Visual/Body.material_override = _material
	$Visual/Head.material_override = _material
	_add_contact_shadow()
	if target == null:
		target = get_tree().get_first_node_in_group("player") as Node3D
	_update_visual()
	health_changed.emit(health, definition.max_health)


func _advance_actor_clock(delta: float) -> float:
	var twin_rate: float = 1.0
	if is_instance_valid(target) and target is PlayerController:
		twin_rate = (target as PlayerController).twin_weave_rate()
	return time_scale_channel.advance(delta, twin_rate)


func _physics_process(delta: float) -> void:
	_step_ai(delta, _advance_actor_clock(delta))


func _step_ai(delta: float, rate: float) -> void:
	delta *= rate
	if delta <= 0.0 or state == State.DEAD or definition == null:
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
					desired = offset.normalized() * definition.move_speed * statuses.move_speed_factor() + _separation()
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
	velocity *= rate
	move_and_slide()
	velocity /= rate
	if state == State.LUNGE:
		_try_attack()
	_update_visual()


func take_hit(hit: Dictionary) -> void:
	if state == State.DEAD:
		return
	var damage: float = Hit.damage_of(hit)
	if is_finite(damage) and damage > 0.0:
		_damage(damage, hit.get(Hit.SOURCE) as Node)
	if state == State.DEAD:
		return
	var knockback: Vector3 = Hit.knockback_of(hit)
	if knockback.is_finite():
		_impulse += knockback * (1.0 - definition.knockback_resistance)
		_impulse.y = 0.0
	statuses.apply_hit(hit)
	var hold: float = profile.hit_stun_time if damage > 0.0 or not knockback.is_zero_approx() else 0.0
	if statuses.is_stunned():
		hold = maxf(hold, statuses.remaining(StatusSet.STUNNED))
	if hold > 0.0:
		var hit_remaining: float = _remaining if state == State.HIT_STUN else 0.0
		state = State.HIT_STUN
		_remaining = maxf(hit_remaining, hold)
	_update_visual()


func has_status(status: StringName) -> bool:
	return statuses.has(status)


func _damage(amount: float, source: Node = null) -> void:
	if state == State.DEAD:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health, definition.max_health)
	if health <= 0.0:
		state = State.DEAD
		if definition.is_elite and is_instance_valid(source) and source.has_method(&"apply_impact_slowdown"):
			source.call(&"apply_impact_slowdown", CombatFeedbackProfile.Impact.ELITE_KILL)
		remove_from_group("enemies")
		died.emit(global_position)
		queue_free()


func _update_statuses(delta: float) -> void:
	var dot: float = statuses.tick(delta)
	if dot > 0.0:
		_damage(dot)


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
	if not hit_connects(offset, _direction, profile.hit_radius, profile.hit_arc_degrees):
		return
	_attack_hit = true
	if target.has_method("is_invulnerable") and target.call("is_invulnerable"):
		return
	var hit: Dictionary = Hit.make(definition.attack_damage, Vector3.ZERO, [], self,
		definition.element, global_position)
	attack_landed.emit(target, hit)
	if target.has_method("take_hit"):
		target.call("take_hit", hit)


## T-065: pure enemy hit test. The target must be within `reach` (center to center) and inside
## the arc in front of the locked lunge direction; a sidestep out of the lane is a clean miss.
static func hit_connects(offset: Vector3, lunge_direction: Vector3, reach: float, arc_degrees: float) -> bool:
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var distance: float = flat.length()
	if distance > reach:
		return false
	var dir: Vector3 = Vector3(lunge_direction.x, 0.0, lunge_direction.z)
	if distance < 0.001 or dir.is_zero_approx():
		return true
	return dir.normalized().angle_to(flat / distance) <= deg_to_rad(arc_degrees)


func _update_visual() -> void:
	if _material == null:
		return
	var col: Color = profile.body_color
	var glow_col: Color = Color(0.0, 0.0, 0.0, 1.0)
	var glow_str: float = 0.0
	if has_status(&"burning"):
		col = profile.burn_color
		glow_col = profile.burn_color
		glow_str = 0.45
	elif has_status(&"soaked"):
		col = profile.soaked_color
	visual.rotation.x = 0.0
	if state == State.WINDUP:
		col = profile.telegraph_color
		glow_col = profile.telegraph_color
		glow_str = 0.65
		visual.rotation.x = deg_to_rad(-profile.windup_lean_degrees)
	elif state == State.LUNGE:
		col = profile.attack_color
		glow_col = profile.attack_color
		glow_str = 0.45
	_material.base_color = col
	_material.emission_color = glow_col
	_material.emission_intensity = glow_str
	if not _direction.is_zero_approx() and state in [State.WINDUP, State.LUNGE]:
		rotation.y = atan2(_direction.x, _direction.z)


func _add_contact_shadow() -> void:
	var cs := MeshInstance3D.new()
	cs.name = "ContactShadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(profile.body_radius * 2.8, profile.body_radius * 2.8)
	quad.orientation = PlaneMesh.FACE_Y
	cs.mesh = quad
	var mat := ShaderMaterial.new()
	if ResourceLoader.exists("res://render/contact_shadow.gdshader"):
		mat.shader = load("res://render/contact_shadow.gdshader") as Shader
	cs.material_override = mat
	cs.position = Vector3(0.0, 0.018, 0.0)
	cs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cs.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(cs)
