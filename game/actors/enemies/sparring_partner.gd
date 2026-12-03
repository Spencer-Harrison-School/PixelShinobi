class_name SparringPartner
extends Grunt
## One rigged melee opponent. Grunt still owns damage, telegraphs and interruptions.
@export var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
var _base_slots: Dictionary[String, Dictionary] = {}
var _animator: PlayerAnimator
var _renderer: ShinobiNatureRenderer
var _strike: TaijutsuMove
var _last_state: int = -1
var _attack_elapsed: float = 0.0
var _recoil_remaining: float = 0.0
var _recoil_direction: Vector3 = Vector3.ZERO
var _glance_remaining: float = 0.0
var _glance_side: float = 1.0

func _ready() -> void:
	super._ready()
	$Visual/Body.hide()
	$Visual/Head.hide()
	collision_mask = 3
	_renderer = ShinobiNatureRenderer.new()
	add_child(_renderer)
	_animator = PlayerAnimator.new()
	add_child(_animator)
	_animator.bind_model($Visual/SparringModel)
	run_launched.connect(_animator.play_run_launch)
	skid_started.connect(_animator.play_skid_stop)
	_renderer.bind_model($Visual/SparringModel)
	var palette: Nature = preload("res://data/natures/water.tres").duplicate() as Nature
	_renderer.apply_nature(palette)
	_capture_base_slots()
	var style: TaijutsuStyle = preload("res://data/taijutsu/gentle_palm.tres")  # its opening palm (T-068)
	_strike = style.moves[0].duplicate() as TaijutsuMove
	_strike.startup = definition.telegraph_time
	_strike.active = definition.attack_active_time
	_strike.recovery = definition.attack_recovery

func _physics_process(delta: float) -> void:
	var rate: float = _advance_actor_clock(delta)
	var local_delta: float = delta * rate
	# Grunt gates approach and attacks on ai_enabled (T-062) and keeps stepping reactions.
	_step_ai(delta, rate)
	if _animator == null:
		return
	if state != _last_state:
		if state == State.WINDUP:
			_attack_elapsed = 0.0
			_animator.play_move(_strike)
		elif state == State.HIT_STUN and _reaction < 0:
			_animator.play_hit()
		_last_state = state
	# Sample gameplay phase progress, so presentation never runs ahead of a wind-up.
	if attack_phase() != EnemyAttackPose.Phase.NONE:
		match attack_phase():
			EnemyAttackPose.Phase.WINDUP:
				_attack_elapsed = attack_progress() * _strike.startup
			EnemyAttackPose.Phase.ACTIVE:
				_attack_elapsed = _strike.startup + attack_progress() * _strike.active
			EnemyAttackPose.Phase.RECOVERY:
				_attack_elapsed = _strike.startup + _strike.active + attack_progress() * _strike.recovery
		_animator.sync_move(_strike, _attack_elapsed, local_delta)
	elif state == State.APPROACH:
		_animator.play_locomotion(locomotion_moving)
		_animator.set_locomotion_speed(Vector2(velocity.x, velocity.z).length())
	_animator.tick(local_delta)
	telegraph.apply_rig(_animator._skeleton, attack_phase(), attack_progress())
	_recoil_remaining = maxf(0.0, _recoil_remaining - delta)
	_glance_remaining = maxf(0.0, _glance_remaining - delta)
	_apply_material_response()
	var recoil: float = sin(PI * clampf(_recoil_remaining / maxf(feedback_profile.recoil_duration, 0.001), 0.0, 1.0))
	visual.position += _recoil_direction * recoil * feedback_profile.recoil_distance
	if _glance_remaining > 0.0:
		var skeleton: Skeleton3D = _animator._skeleton
		var bone: int = skeleton.find_bone("Forearm_L" if _glance_side < 0.0 else "Forearm_R")
		if bone >= 0:
			var amount: float = _glance_remaining / maxf(feedback_profile.deflection_duration, 0.001)
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion(Vector3.FORWARD, _glance_side * 0.3 * amount))

func _start_reaction(hit: Dictionary, incoming: int) -> bool:
	if not super._start_reaction(hit, incoming):
		return false
	_attack_elapsed = 0.0
	if _animator != null and _animator.has_clip(&"hit"):
		_animator._play(&"hit", 0.0, true)
		var clips: AnimationPlayer = _animator._anim_player
		var length: float = clips.get_animation(&"hit").length
		var start: float = length * _reaction_offset()
		clips.speed_scale = (length - start) / _reaction_duration
		clips.seek(start, true)
	return true


func take_hit(hit: Dictionary) -> void:
	var incoming: StringName = hit.get(Hit.CONTACT_FAMILY, &"")
	var glance: bool = feedback_profile.enabled and feedback_profile.deflections_enabled and ContactChoreography.compatible(incoming, &"hand", state == State.LUNGE)
	var direction: Vector3 = hit.get(Hit.DIRECTION, Hit.knockback_of(hit))
	super.take_hit(hit)
	if state == State.DEAD or not feedback_profile.enabled:
		return
	_recoil_direction = direction.normalized() if not direction.is_zero_approx() else Vector3.BACK
	_recoil_remaining = feedback_profile.recoil_duration
	if glance:
		_glance_remaining = feedback_profile.deflection_duration
		_glance_side = ContactChoreography.side_for(direction, _direction)

func _update_visual() -> void:
	super._update_visual()
	# Telegraph silhouette/lean remains owned by Grunt; rig poses add readable hands.

func _apply_material_response() -> void:
	if _renderer == null:
		return
	for slot: String in _base_slots:
		var material: StylizedMaterial = _renderer._slot_materials[slot]
		var baseline: Dictionary = _base_slots[slot]
		material.base_color = baseline["base"]
		material.emission_color = baseline["emission"]
		material.emission_intensity = baseline["intensity"]
		if state == State.WINDUP and telegraph_profile.color_enabled:
			material.base_color = material.base_color.lerp(profile.telegraph_color, 0.45)
			material.emission_color = profile.telegraph_color
			material.emission_intensity = telegraph_profile.glow_strength
		elif _recoil_remaining > 0.0 and feedback_profile.enabled:
			material.emission_color = material.base_color
			material.emission_intensity += _recoil_remaining / maxf(feedback_profile.recoil_duration, 0.001) * 0.65
		_apply_hit_flash(material)


## The rig keeps its own slot materials; flash them without re-running the Grunt pose.
func set_hit_flash(amount: float) -> void:
	hit_flash = clampf(amount, 0.0, 1.0) if is_finite(amount) else 0.0
	_apply_material_response()


func apply_style_profile(style: VisualStyleProfile) -> void:
	if _renderer == null:
		return
	_renderer.style_profile = style
	_renderer.apply_nature(_renderer.nature)
	_capture_base_slots()


func _capture_base_slots() -> void:
	_base_slots.clear()
	for slot: String in _renderer._slot_materials:
		var material: StylizedMaterial = _renderer._slot_materials[slot]
		_base_slots[slot] = {"base": material.base_color, "emission": material.emission_color, "intensity": material.emission_intensity}
