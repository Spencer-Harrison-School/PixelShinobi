class_name Grunt
extends CharacterBody3D
## Takes hits in the shared Hit format (core/combat/hit.gd) and resolves them in the order of
## docs/tech/combat-model.md §2: damage, enhancement stacks, hit reaction and knockback, then
## crowd control (EnemyControl) and statuses (StatusSet), and reports the result to the hit's
## source. Authored reactions suspend attacks until recovery; crowd control holds hit-stun.

signal died(position: Vector3)
signal health_changed(current: float, maximum: float)
signal status_changed(status: StringName, active: bool)
signal attack_landed(target: Node3D, hit: Dictionary)
signal attack_telegraphed(attack: EnemyDef)
signal run_launched
signal skid_started

enum State { APPROACH, WINDUP, LUNGE, RECOVER, HIT_STUN, DEAD, STAGGER, FLYBACK, POP_UP, KNOCKDOWN }

const REACTION_STATES: Array[State] = [
	State.HIT_STUN, State.STAGGER, State.FLYBACK, State.POP_UP, State.KNOCKDOWN,
]

@export var definition: EnemyDef
@export var profile: GruntProfile = preload("res://data/enemies/grunt_profile.tres")
@export var crowd_control: CrowdControlProfile = preload("res://data/combat/crowd_control.tres")
@export var stack_profile: EnhancementStackProfile = preload("res://data/combat/enhancement_stacks.tres")
@export var telegraph_profile: EnemyTelegraphProfile = preload("res://data/enemies/telegraph_profile.tres")
@export var movement_profile: CharacterMovementProfile = preload("res://data/movement/character_movement.tres")
@export var target: Node3D

var ai_enabled: bool = true
var combat_voice: CombatVoice
var health: float = 0.0
var state: State = State.APPROACH
var _remaining: float = 0.0
var _direction: Vector3 = Vector3.ZERO
var _impulse: Vector3 = Vector3.ZERO
var _attack_hit: bool = false
var statuses := StatusSet.new()
var control := EnemyControl.new()
var stacks := EnhancementStacks.new()
var _pips: StackPips
var _material: StylizedMaterial
var time_scale_channel := TimeScaleChannel.new()
var _reaction: int = -1
var _reaction_duration: float = 0.0
var _reaction_elapsed: float = 0.0
var _reaction_travel: Vector3 = Vector3.ZERO
var _shake_remaining: float = 0.0
## Hit flash whiteness (0-1), driven frame by frame by the attacker's ImpactFeedback (T-064).
var hit_flash: float = 0.0
var telegraph: EnemyAttackTelegraph
## Recovery after a reaction is different from the authored attack's follow-through.
var _recovering_attack: bool = false
var run_motion: RunMotion = RunMotion.new()
var locomotion_moving: bool = false
## Voluntary motion stays separate from knockback so acceleration cannot amplify an impulse.
var _locomotion_velocity: Vector3 = Vector3.ZERO

@onready var visual: Node3D = $Visual


func _ready() -> void:
	if definition == null or profile == null:
		push_error("Grunt requires an EnemyDef and GruntProfile")
		queue_free()
		return
	combat_voice = CombatVoice.new()
	add_child(combat_voice)
	health = maxf(0.0, definition.max_health)
	statuses.status_added.connect(func(id: StringName) -> void: status_changed.emit(id, true))
	statuses.status_expired.connect(func(id: StringName) -> void: status_changed.emit(id, false))
	control.profile = crowd_control if crowd_control != null else CrowdControlProfile.new()
	control.tier = definition.reaction_resistance
	control.changed.connect(_on_control_changed)
	stacks.profile = stack_profile if stack_profile != null else EnhancementStackProfile.new()
	stacks.gained.connect(func(_id: StringName, _count: int) -> void: _update_pips())
	stacks.paid_off.connect(func(_id: StringName) -> void: _update_pips())
	stacks.decayed.connect(func(_id: StringName) -> void: _update_pips())
	_pips = StackPips.attach(self, profile.pip_height, stacks.profile.max_stacks)
	var body_shape: CapsuleShape3D = $CollisionShape3D.shape.duplicate() as CapsuleShape3D
	body_shape.radius = profile.body_radius
	$CollisionShape3D.shape = body_shape
	_material = StylizedMaterial.new()
	_material.roughness = 0.84
	_material.rim_strength = 0.28
	_material.edge_strength = 1.0
	$Visual/Body.material_override = _material
	$Visual/Head.material_override = _material
	telegraph = EnemyAttackTelegraph.new()
	add_child(telegraph)
	telegraph.setup(self)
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


func set_ai_enabled(value: bool) -> void:
	ai_enabled = value
	if not value and state in [State.WINDUP, State.LUNGE]:
		_cancel_attack_presentation()
		state = State.APPROACH
		_remaining = 0.0
		velocity = Vector3.ZERO
		_locomotion_velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	_step_ai(delta, _advance_actor_clock(delta))


func _step_ai(delta: float, rate: float) -> void:
	delta *= rate
	if delta <= 0.0 or state == State.DEAD or definition == null:
		return
	# Lab reset/distance controls explicitly zero the body's velocity. Honor that reset
	# rather than restoring a cached run/lunge on the following tick.
	if Vector2(velocity.x, velocity.z).is_zero_approx():
		if not _locomotion_velocity.is_zero_approx() or run_motion.is_sliding() or run_motion.run_time > 0.0:
			run_motion.cancel_action()
		_locomotion_velocity = Vector3.ZERO
	_update_statuses(delta)
	if state == State.DEAD:
		return
	_shake_remaining = maxf(0.0, _shake_remaining - delta)
	var previous_remaining: float = _remaining
	_remaining = maxf(0.0, _remaining - delta)
	var desired: Vector3 = Vector3.ZERO
	locomotion_moving = false
	match state:
		State.APPROACH:
			if ai_enabled and is_instance_valid(target):
				var offset: Vector3 = target.global_position - global_position
				offset.y = 0.0
				if offset.length() <= definition.attack_range:
					_direction = offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
					state = State.WINDUP
					_remaining = maxf(0.0, definition.telegraph_time)
					_recovering_attack = true
					telegraph.start_cue()
					attack_telegraphed.emit(definition)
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
			if _reaction < 0 and _remaining <= 0.0 and control.can_act():
				state = State.APPROACH
				_recovering_attack = false
	if _reaction >= 0:
		_step_reaction(delta)
	if state == State.APPROACH:
		var intent: Vector3 = desired.normalized() if not desired.is_zero_approx() else Vector3.ZERO
		if run_motion.should_skid(intent, velocity, delta, movement_profile.release_threshold,
			definition.move_speed * movement_profile.skid_min_speed_fraction,
			movement_profile.skid_min_time, movement_profile.release_grace):
			var distance: float = movement_profile.slide_distance * definition.move_speed / movement_profile.reference_run_speed
			run_motion.start_slide(run_motion.run_direction, distance, movement_profile.slide_duration)
			velocity.x = run_motion.slide_direction.x * run_motion.slide_peak
			velocity.z = run_motion.slide_direction.z * run_motion.slide_peak
			skid_started.emit()
		if run_motion.should_launch(intent, velocity, movement_profile.release_threshold, movement_profile.launch_max_speed):
			run_launched.emit()
		var slide: Vector3 = run_motion.slide_velocity(intent, delta, movement_profile.skid_cancel_threshold)
		locomotion_moving = not intent.is_zero_approx() and slide.is_zero_approx()
		if not slide.is_zero_approx():
			desired = slide
		if not desired.is_zero_approx():
			rotation.y = atan2(desired.x, desired.z)
	else:
		run_motion.cancel_action()
	if not control.takes_knockback():
		_impulse = Vector3.ZERO
	_impulse = _impulse.move_toward(Vector3.ZERO, profile.knockback_drag * delta)
	var horizontal: Vector3 = GroundMovement.accelerate(_locomotion_velocity, desired, movement_profile.acceleration, delta) if state == State.APPROACH else desired
	_locomotion_velocity = horizontal
	velocity.x = horizontal.x + _impulse.x
	velocity.z = horizontal.z + _impulse.z
	velocity.y = 0.0 if not ai_enabled or is_on_floor() else velocity.y - profile.gravity * delta
	velocity *= rate
	GroundMovement.slide(self, movement_profile, ai_enabled and state in [State.APPROACH, State.LUNGE])
	velocity /= rate
	for index: int in get_slide_collision_count():
		var normal: Vector3 = get_slide_collision(index).get_normal()
		if _locomotion_velocity.dot(normal) < 0.0:
			_locomotion_velocity = _locomotion_velocity.slide(normal)
	_locomotion_velocity.y = 0.0
	if ai_enabled and state == State.LUNGE:
		_try_attack()
	_update_visual()


## Resolves a hit in the order of docs/tech/combat-model.md §2 and reports the result to the
## hit's source (HitResolution.report).
func take_hit(hit: Dictionary) -> void:
	# 1. Gate.
	if state == State.DEAD:
		return
	var result: Dictionary = { HitResolution.HIT_CLASS: Hit.class_of(hit), HitResolution.KILLED: false }
	# 2. Damage. A killing hit still runs the stack step and is still reported.
	var damage: float = Hit.damage_of(hit)
	if is_finite(damage) and damage > 0.0:
		if combat_voice != null:
			combat_voice.hurt(damage)
		_damage(damage, hit.get(Hit.SOURCE) as Node)
	# 3. Enhancement stacks (enhancement hits only). Step 4 is the attacker's, on report.
	result.merge(stacks.register_hit(hit), true)
	result[HitResolution.STACK_ID] = stacks.stack_id
	if state == State.DEAD:
		result[HitResolution.KILLED] = true
		stacks.clear()
		_finish_hit(hit, result)
		return
	# 6. Hit reaction and knockback, if the control state allows.
	var knockback: Vector3 = Hit.knockback_of(hit)
	if not knockback.is_finite():
		knockback = Vector3.ZERO
	var incoming: int = int(hit.get(Hit.REACTION, -1))
	var has_reaction: bool = incoming >= 0 and incoming < REACTION_STATES.size()
	if has_reaction:
		_start_reaction(hit, incoming)
	# 7. Crowd control and statuses.
	var resisted_control: bool = HitResolution.apply_statuses(hit, statuses, control)
	if not control.reaction_travels():
		_impulse = Vector3.ZERO
		_reaction_travel = Vector3.ZERO
	if has_reaction:
		if resisted_control:
			_shake_remaining = profile.resisted_shake_time
		_hold_for_control()
		_finish_hit(hit, result)
		return
	if definition.reaction_resistance != EnemyDef.ReactionResistance.WEAK:
		if damage > 0.0 or not knockback.is_zero_approx() or resisted_control:
			_shake_remaining = profile.resisted_shake_time
		_hold_for_control()
		_finish_hit(hit, result)
		return
	if control.takes_knockback():
		_impulse += knockback * (1.0 - definition.knockback_resistance)
		_impulse.y = 0.0
	var hold: float = profile.hit_stun_time if damage > 0.0 or not knockback.is_zero_approx() else 0.0
	if not control.can_act():
		hold = maxf(hold, control.remaining())
	if hold > 0.0 and _reaction < 0:
		var hit_remaining: float = _remaining if state == State.HIT_STUN else 0.0
		state = State.HIT_STUN
		_remaining = maxf(hit_remaining, hold)
	_finish_hit(hit, result)


## Crowd control without a reaction holds the enemy in hit-stun (cancelling a wind-up).
func _hold_for_control() -> void:
	if _reaction >= 0 or control.can_act():
		return
	var hit_remaining: float = _remaining if state == State.HIT_STUN else 0.0
	state = State.HIT_STUN
	_remaining = maxf(hit_remaining, control.remaining())


## 8. Stuck items would return here (T-082). Then report to the attacker.
func _finish_hit(hit: Dictionary, result: Dictionary) -> void:
	if state not in [State.WINDUP, State.LUNGE, State.RECOVER]:
		_cancel_attack_presentation()
	result[HitResolution.CONTROL] = control.control_state()
	if state != State.DEAD:
		_update_visual()
	_update_pips()
	HitResolution.report(self, hit, result)


func _start_reaction(hit: Dictionary, incoming: int) -> bool:
	var resistance: EnemyDef.ReactionResistance = definition.reaction_resistance
	var minimum_reaction: int = Hit.Reaction.STUN
	match resistance:
		EnemyDef.ReactionResistance.ELITE:
			minimum_reaction = Hit.Reaction.STAGGER
		EnemyDef.ReactionResistance.BOSS:
			minimum_reaction = Hit.Reaction.KNOCKDOWN
	if incoming < minimum_reaction or (
			resistance != EnemyDef.ReactionResistance.WEAK and _reaction >= 0):
		_shake_remaining = profile.resisted_shake_time
		return false
	if resistance == EnemyDef.ReactionResistance.ELITE:
		incoming = Hit.Reaction.STAGGER
	if incoming < _reaction:
		_shake_remaining = profile.resisted_shake_time
		return false

	var source: Node3D = hit.get(Hit.SOURCE) as Node3D
	var away: Vector3 = global_position - source.global_position if is_instance_valid(source) else Vector3.ZERO
	away.y = 0.0
	if away.is_zero_approx():
		away = hit.get(Hit.DIRECTION, Vector3.ZERO)
		away.y = 0.0
	if away.is_zero_approx():
		away = -global_transform.basis.z
	away = away.normalized()
	rotation.y = atan2(-away.x, -away.z)
	_reaction = incoming
	_cancel_attack_presentation()
	state = REACTION_STATES[incoming]
	_reaction_elapsed = 0.0
	var durations: Array[float] = [profile.hit_stun_time, profile.stagger_time,
		profile.flyback_time, profile.pop_up_time, profile.knockdown_time]
	_reaction_duration = maxf(durations[incoming], 0.001)
	_remaining = _reaction_duration
	_shake_remaining = 0.0
	var distance: float = float(hit.get(Hit.TRANSLATION, 0.0))
	_reaction_travel = away * distance / maxf(0.1, definition.reaction_mass) if is_finite(distance) else Vector3.ZERO
	_impulse = Hit.knockback_of(hit) * (1.0 - definition.knockback_resistance)
	if not _impulse.is_finite():
		_impulse = Vector3.ZERO
	_impulse.y = 0.0
	# Inside a trap the reaction plays in place (combat-model §1).
	if not control.reaction_travels():
		_reaction_travel = Vector3.ZERO
		_impulse = Vector3.ZERO
	return true


func _step_reaction(delta: float) -> void:
	var before: float = _reaction_elapsed / _reaction_duration
	_reaction_elapsed = minf(_reaction_duration, _reaction_elapsed + delta)
	var after: float = _reaction_elapsed / _reaction_duration
	_remaining = _reaction_duration - _reaction_elapsed
	# Ease the travel out after impact. Move in meters so the endpoint is tick-rate independent.
	var travel_fraction: float = (1.0 - before) ** 2 - (1.0 - after) ** 2
	if not _reaction_travel.is_zero_approx():
		var collision: KinematicCollision3D = move_and_collide(_reaction_travel * travel_fraction)
		if collision != null:
			_reaction_travel = _reaction_travel.slide(collision.get_normal())
	if after >= 1.0:
		_reaction = -1
		_remaining = control.remaining()
		state = State.HIT_STUN if not control.can_act() else State.RECOVER


## Burning, soaked, slowed and bleeding come from the StatusSet; stunned and trapped from
## EnemyControl.
func has_status(status: StringName) -> bool:
	match status:
		StatusSet.STUNNED:
			return control.is_stunned()
		StatusSet.TRAPPED:
			return control.is_trapped()
	return statuses.has(status)


func _on_control_changed(new_state: EnemyControl.ControlState) -> void:
	status_changed.emit(StatusSet.STUNNED, new_state == EnemyControl.ControlState.STUNNED)
	status_changed.emit(StatusSet.TRAPPED, new_state == EnemyControl.ControlState.TRAPPED)


func _update_pips() -> void:
	if _pips != null and is_instance_valid(_pips):
		_pips.show_stacks(stacks.count, stacks.color)


func _damage(amount: float, source: Node = null) -> void:
	if state == State.DEAD:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health, definition.max_health)
	if health <= 0.0:
		if combat_voice != null:
			combat_voice.release_tail()
		_cancel_attack_presentation()
		state = State.DEAD
		if definition.is_elite and is_instance_valid(source) and source.has_method(&"apply_impact_slowdown"):
			source.call(&"apply_impact_slowdown", CombatFeedbackProfile.Impact.ELITE_KILL)
		remove_from_group("enemies")
		died.emit(global_position)
		queue_free()


func _update_statuses(delta: float) -> void:
	control.tick(delta)
	stacks.tick(delta)
	var dot: float = statuses.tick(delta)
	if dot > 0.0:
		_damage(dot)
	if control.is_trapped() and state != State.DEAD:
		_update_visual()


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

## Hit-flash hook (T-064). The attacker's ImpactFeedback sets it on contact and clears it a
## frame or two later; it runs in real time, so the flash shows during hit stop.
func set_hit_flash(amount: float) -> void:
	hit_flash = clampf(amount, 0.0, 1.0) if is_finite(amount) else 0.0
	if _material != null:
		_update_visual()


func _apply_hit_flash(material: StylizedMaterial) -> void:
	if hit_flash <= 0.0:
		return
	material.base_color = material.base_color.lerp(Color.WHITE, hit_flash)
	material.emission_color = Color.WHITE
	material.emission_intensity = maxf(material.emission_intensity, hit_flash * 1.5)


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
	visual.rotation = Vector3.ZERO
	visual.position = Vector3.ZERO
	visual.scale = Vector3.ONE
	if telegraph != null and _reaction < 0:
		telegraph.apply_root(visual, attack_phase(), attack_progress())
	if state == State.WINDUP:
		if telegraph_profile.color_enabled:
			col = profile.telegraph_color
			glow_col = profile.telegraph_color
			glow_str = telegraph_profile.glow_strength
	elif state == State.LUNGE:
		col = profile.attack_color
		glow_col = profile.attack_color
		glow_str = 0.45
	_apply_reaction_pose()
	if control.is_trapped():
		# T-092: trapped enemies float inside their water sphere while keeping any in-place reaction pose.
		var bob: float = 0.08 * sin(float(Time.get_ticks_msec()) * 0.005 + float(get_instance_id() % 7))
		visual.position.y += 0.55 + bob
		visual.rotation.x += 0.14
		visual.rotation.z += 0.08 * cos(float(Time.get_ticks_msec()) * 0.004)
	_material.base_color = col
	_material.emission_color = glow_col
	_material.emission_intensity = glow_str
	_apply_hit_flash(_material)
	if not _direction.is_zero_approx() and state in [State.WINDUP, State.LUNGE]:
		rotation.y = atan2(_direction.x, _direction.z)


func attack_phase() -> EnemyAttackPose.Phase:
	if _reaction >= 0:
		return EnemyAttackPose.Phase.NONE
	match state:
		State.WINDUP:
			return EnemyAttackPose.Phase.WINDUP
		State.LUNGE:
			return EnemyAttackPose.Phase.ACTIVE
		State.RECOVER:
			if _recovering_attack:
				return EnemyAttackPose.Phase.RECOVERY
	return EnemyAttackPose.Phase.NONE


func attack_progress() -> float:
	var duration: float = definition.telegraph_time
	match attack_phase():
		EnemyAttackPose.Phase.ACTIVE:
			duration = definition.attack_active_time
		EnemyAttackPose.Phase.RECOVERY:
			duration = definition.attack_recovery
		EnemyAttackPose.Phase.NONE:
			return 0.0
	return clampf(1.0 - _remaining / maxf(duration, 0.001), 0.0, 1.0)


func _cancel_attack_presentation() -> void:
	_recovering_attack = false
	if telegraph != null:
		telegraph.cancel_cue()


func _reaction_offset() -> float:
	if _reaction < 0 or _reaction >= profile.reaction_start_offsets.size():
		return 0.0
	return clampf(profile.reaction_start_offsets[_reaction], 0.0, 0.95)


func _apply_reaction_pose() -> void:
	if _reaction >= 0:
		var progress: float = _reaction_elapsed / _reaction_duration
		var phase: float = lerpf(_reaction_offset(), 1.0, progress)
		var pose: float = sin(PI * phase)
		match _reaction:
			Hit.Reaction.STUN:
				visual.rotation.x = -0.25 * pose
				visual.scale = Vector3(1.0 + 0.12 * pose, 1.0 - 0.16 * pose, 1.0 + 0.12 * pose)
			Hit.Reaction.STAGGER:
				visual.rotation = Vector3(-0.52, 0.0, 0.2) * pose
			Hit.Reaction.FLYBACK:
				visual.rotation = Vector3(-0.78 * pose, TAU * progress, 0.0)
			Hit.Reaction.POP_UP:
				visual.position.y = profile.pop_up_height * pose
				visual.rotation = Vector3(-0.4, 0.0, 0.36) * pose
			Hit.Reaction.KNOCKDOWN:
				visual.rotation.x = -PI * 0.5 * (1.0 - smoothstep(0.72, 1.0, phase))
				visual.position.y = 0.18 * pose
	if _shake_remaining > 0.0:
		var strength: float = _shake_remaining / maxf(profile.resisted_shake_time, 0.001)
		var oscillation: float = (1.0 - strength) * TAU * 2.0
		visual.position.x += cos(oscillation) * strength * profile.resisted_shake_distance
		visual.position.y += sin(oscillation + PI * 0.25) * strength * profile.resisted_shake_distance
		visual.rotation.y += cos(oscillation) * strength * deg_to_rad(profile.resisted_shake_degrees)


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
