class_name ShaderLabCombatPreview
extends Node3D
## Shader-lab adapter around the actual combat actors. Only this node advances their clock.
signal contact(event: Dictionary)
signal move_changed(move: TaijutsuMove)

@export var target_distance: float = 1.0
@export var stage_half_size: float = 10.5
@export var mixed_pattern: String = "LLHLHHLL"
var player: PlayerController
var music_player: AdaptiveMusicPlayer
var target: SparringPartner
var style: TaijutsuStyle
var enabled: bool = false
var live_controls: bool = true
var input_blocked: bool = false
var playing: bool = true
var speed: float = 1.0
## T-060: global game-speed multiplier (e.g. 1.0 to 1.35) for testing faster combat feel.
var game_speed: float = 1.0
var mixed_loop: bool = false
var target_attacks: bool = false
var contact_count: int = 0
var _pattern_index: int = 0
var _repeat_move: TaijutsuMove
var _scrubbed: bool = false

func _ready() -> void:
	_build_collision_stage()
	player = preload("res://actors/player/player.tscn").instantiate() as PlayerController
	player.enable_player_input = false
	player.feedback_profile = preload("res://render/default_combat_feedback_profile.tres").duplicate() as CombatFeedbackProfile
	add_child(player)
	player.set_physics_process(false)
	player.weave_input.set_physics_process(false)
	player._feedback.set_process(false)
	music_player = AdaptiveMusicPlayer.new()
	music_player.name = "AdaptiveMusicPlayer"
	music_player.track = preload("res://data/audio/shibuki_combat.tres")
	music_player.muted = true
	add_child(music_player)
	music_player.bind_player(player)
	player.confirmed_contact.connect(func(event: Dictionary) -> void:
		contact_count += 1
		contact.emit(event))
	player.move_started.connect(func(move: TaijutsuMove) -> void: move_changed.emit(move))
	target = preload("res://actors/enemies/sparring_partner.tscn").instantiate() as SparringPartner
	target.definition = preload("res://data/enemies/sparring_partner.tres").duplicate() as EnemyDef
	target.definition.max_health = 10000.0
	target.target = player
	add_child(target)
	target.feedback_profile = target.feedback_profile.duplicate() as CombatFeedbackProfile
	target.set_physics_process(false)
	target.set_ai_enabled(false)
	set_style(preload("res://data/taijutsu/wind_step.tres"))
	set_enabled(false)

func _build_collision_stage() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "CombatFloor"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(stage_half_size * 2.0, 0.2, stage_half_size * 2.0)
	collision.shape = shape
	collision.position.y = -0.24
	floor_body.add_child(collision)
	add_child(floor_body)
	var dais := StaticBody3D.new()
	var dais_collision := CollisionShape3D.new()
	var dais_shape := CylinderShape3D.new()
	dais_shape.radius = 2.05
	dais_shape.height = 0.14
	dais_collision.shape = dais_shape
	dais_collision.position.y = -0.07
	dais.add_child(dais_collision)
	add_child(dais)
	for side: int in 4:
		var wall := StaticBody3D.new()
		var wall_collision := CollisionShape3D.new()
		var wall_shape := BoxShape3D.new()
		wall_shape.size = Vector3(0.25, 4.0, stage_half_size * 2.0)
		wall_collision.shape = wall_shape
		wall.add_child(wall_collision)
		wall.position = Vector3(stage_half_size if side % 2 == 0 else -stage_half_size, 1.0, 0.0).rotated(Vector3.UP, PI * 0.5 if side > 1 else 0.0)
		wall.rotation.y = PI * 0.5 if side > 1 else 0.0
		add_child(wall)

func set_enabled(value: bool) -> void:
	enabled = value
	visible = value
	music_player.set_muted(not value)
	player.collision_layer = 2 if value else 0
	target.collision_layer = 4 if value else 0
	player.enable_player_input = value and live_controls
	if value:
		player.weave_input.set_input_locked(not live_controls or player.prepared_jutsu != null or player.state in [PlayerController.State.DASH, PlayerController.State.HIT_STUN, PlayerController.State.DEAD])
	if not value:
		_end_weave_locally()
		player.weave_input.set_input_locked(true)
		player._feedback.reset()
		_clear_patches()

func set_style(value: TaijutsuStyle) -> void:
	style = value
	_repeat_move = null
	player.set_taijutsu_style(value)
	_pattern_index = 0
	_scrubbed = false

func set_live_controls(value: bool) -> void:
	live_controls = value
	mixed_loop = false
	_repeat_move = null
	player.set_taijutsu_style(style)
	player.enable_player_input = enabled and value
	_end_weave_locally()
	player.weave_input.set_input_locked(not value or player.prepared_jutsu != null)
	_scrubbed = false

func request_attack(heavy: bool) -> bool:
	if _scrubbed or _repeat_move != null:
		_repeat_move = null
		_scrubbed = false
		player.set_taijutsu_style(style)
	return player.trigger_heavy_press() if heavy else player.trigger_light_attack()

func inspect_move(move: TaijutsuMove) -> void:
	set_live_controls(false)
	mixed_loop = false
	_repeat_move = move
	# A temporary validated library isolates the selected clip without changing core routing.
	var library: TaijutsuStyle = style.duplicate() as TaijutsuStyle
	library.moves = []
	for kind: int in [TaijutsuStyle.ComboInput.LIGHT, TaijutsuStyle.ComboInput.HEAVY]:
		var entry: TaijutsuMove = move if move.input == kind else TaijutsuSelector.choose(style, kind as TaijutsuStyle.ComboInput)
		var copy: TaijutsuMove = entry.duplicate() as TaijutsuMove
		copy.entry_stances = [&"neutral", &"left", &"right"]
		library.moves.append(copy)
	player.set_taijutsu_style(library)
	if move.input == TaijutsuStyle.ComboInput.HEAVY:
		player.trigger_heavy_press()
	else:
		player.trigger_light_attack()

func scrub(fraction: float) -> void:
	playing = false
	var move: TaijutsuMove = player.taijutsu.current_move
	if move == null:
		move = style.moves[0]
	player.taijutsu.cancel_all()
	player.state = PlayerController.State.ATTACK
	player.animator.play_move(move)
	var elapsed: float = time_for_source_progress(move, fraction)
	player.animator.sync_move(move, elapsed, 1.0)
	# Sampling poses is inspection: it never delivers damage, spends chakra or emits contact.
	player.taijutsu.current_move = move
	player.taijutsu.move_elapsed = elapsed
	_scrubbed = true
	player._feedback.reset()

func resume() -> void:
	playing = true
	if _scrubbed:
		var move: TaijutsuMove = player.taijutsu.current_move
		_scrubbed = false
		player.set_taijutsu_style(style)
		if not live_controls and move != null:
			inspect_move(move)

func prepare_infusion() -> bool:
	if player.state != PlayerController.State.MOVE:
		return false
	var weave := WeaveResult.new()
	weave.right = [Sign.LEFT, Sign.UP, Sign.RIGHT]
	var host_scale: float = Engine.time_scale
	var prepared: bool = player.resolve_weave_result(weave).is_match()
	Engine.time_scale = host_scale
	return prepared

func set_nature(nature: Nature) -> void:
	player.set_nature(nature)

func set_distance(distance: float) -> void:
	target_distance = distance
	var direction: Vector3 = player.aim.normalized()
	target.global_position = player.global_position + direction * distance
	target.velocity = Vector3.ZERO
	target._impulse = Vector3.ZERO

func reset() -> void:
	_end_weave_locally()
	player.clear_preparation()
	player.infusion.clear()
	player.taijutsu.cancel_all()
	player._set_state(PlayerController.State.MOVE)
	player.is_dashing = false
	player._impulse = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.position = Vector3(-0.55, 0.0, 0.0)
	player.aim = global_basis * Vector3.RIGHT
	player.facing = player.aim
	player._strike_aim = player.aim
	player.visual.rotation.y = atan2(player.facing.x, player.facing.z)
	player.health = player.max_health
	player._feedback.reset()
	player._hit_stop_remaining = 0.0
	target._hit_stop_remaining = 0.0
	player._cooldown_remaining = 0.0
	player.chakra_bar.flow(10000.0, -1)
	target.state = Grunt.State.APPROACH
	target._last_state = -1
	target._recoil_remaining = 0.0
	target._glance_remaining = 0.0
	target._pending_hit = false
	target._remaining = 0.0
	target._impulse = Vector3.ZERO
	target.statuses.tick(10000.0)
	target.health = target.definition.max_health
	set_distance(target_distance)
	target._direction = -player.aim
	target.rotation.y = atan2(target._direction.x, target._direction.z)
	_pattern_index = 0
	contact_count = 0
	_scrubbed = false
	player.weave_input.set_input_locked(not live_controls or player.prepared_jutsu != null)
	_clear_patches()

func _clear_patches() -> void:
	for child: Node in get_children():
		if child is GroundPatch or child is JutsuShape:
			# Detach immediately so an invisible wall cannot remain in the physics world.
			remove_child(child)
			child.queue_free()

func _physics_process(delta: float) -> void:
	if not enabled or not playing:
		return
	var host_scale: float = Engine.time_scale
	var twin_scale: float = player.twin_weave_time_scale if player.state == PlayerController.State.TWIN_WEAVE else 1.0
	var clock_scale: float = clampf(speed * game_speed * twin_scale, 0.01, 2.0)
	var dt: float = delta * clock_scale
	# Substep whenever clock_scale > 1.0 so move_and_slide interpolation stays in [0, 1]
	# (never extrapolating through walls) and actions are only polled on substep 0.
	var steps: int = maxi(1, ceili(clock_scale))
	var sub_scale: float = clock_scale / float(steps)
	var sub_dt: float = delta * sub_scale
	player.enable_player_input = live_controls and not input_blocked and not Input.is_physical_key_pressed(KEY_ALT)
	for step_idx: int in steps:
		if not live_controls:
			player.aim = global_basis * Vector3.RIGHT
			player.facing = player.aim
			if mixed_loop and (not player.taijutsu.is_attacking() or player.taijutsu.is_cancel_window_open()) and not mixed_pattern.is_empty():
				request_attack(mixed_pattern[_pattern_index % mixed_pattern.length()] == "H")
				_pattern_index += 1
			elif _repeat_move != null and (not player.taijutsu.is_attacking() or player.taijutsu.is_cancel_window_open()):
				if _repeat_move.input == TaijutsuStyle.ComboInput.HEAVY:
					player.trigger_heavy_press()
				else:
					player.trigger_light_attack()
		var before_player: Vector3 = player.global_position
		player.step_simulation(sub_dt, step_idx == 0)
		# move_and_slide uses the engine tick. Interpolate its collision-clipped displacement
		# for scaled clocks; live 1x controls use the unchanged native movement.
		player.global_position = before_player.lerp(player.global_position, sub_scale)
		player._slash_mesh.visible = false
		target.health = target.definition.max_health
		target.set_ai_enabled(target_attacks)
		if not target_attacks:
			target._update_statuses(sub_dt)
			target._remaining = maxf(0.0, target._remaining - sub_dt)
			if target.state == Grunt.State.HIT_STUN and target._remaining <= 0.0:
				target.state = Grunt.State.APPROACH
		var before_target: Vector3 = target.global_position
		target._physics_process(sub_dt)
		target.global_position = before_target.lerp(target.global_position, sub_scale)
		for child: Node in get_children():
			if child != player and child != target and child.has_method("_physics_process"):
				child.set_physics_process(false)
				child.call("_physics_process", sub_dt)
		if player.state == PlayerController.State.DEAD:
			reset()
			break
	if live_controls and ((not input_blocked and not Input.is_physical_key_pressed(KEY_ALT)) or player.weave_input.is_weaving()):
		player.weave_input._physics_process(dt)
	player._feedback._process(dt)
	Engine.time_scale = host_scale

func source_progress() -> float:
	var move: TaijutsuMove = player.taijutsu.current_move
	if move == null:
		return 0.0
	var elapsed: float = player.taijutsu.move_elapsed
	if elapsed < move.startup:
		return lerpf(0.0, move.animation_contact, elapsed / move.startup)
	if elapsed < move.startup + move.active:
		return lerpf(move.animation_contact, move.animation_recovery, (elapsed - move.startup) / move.active)
	return lerpf(move.animation_recovery, 1.0, clampf((elapsed - move.startup - move.active) / move.recovery, 0.0, 1.0))

func resample_current() -> void:
	for animator: PlayerAnimator in [player.animator, target._animator]:
		var clip: StringName = animator.current_animation_name()
		if animator.has_clip(clip):
			animator._anim_player.play(clip, 0.0)
			animator._anim_player.advance(0.0)
	if player.taijutsu.current_move != null:
		player.animator.sync_move(player.taijutsu.current_move, player.taijutsu.move_elapsed, 0.0)
	if target.state in [Grunt.State.WINDUP, Grunt.State.LUNGE, Grunt.State.RECOVER]:
		target._animator.sync_move(target._strike, target._attack_elapsed, 0.0)

func _end_weave_locally() -> void:
	var host_scale: float = Engine.time_scale
	player._end_weave_state(true)
	Engine.time_scale = host_scale

static func time_for_source_progress(move: TaijutsuMove, fraction: float) -> float:
	var t: float = clampf(fraction, 0.0, 1.0)
	if t < move.animation_contact:
		return move.startup * t / move.animation_contact
	if t < move.animation_recovery:
		return move.startup + move.active * (t - move.animation_contact) / (move.animation_recovery - move.animation_contact)
	return move.startup + move.active + move.recovery * (t - move.animation_recovery) / (1.0 - move.animation_recovery)
