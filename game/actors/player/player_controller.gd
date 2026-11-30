class_name PlayerController
extends CharacterBody3D
## Unsnapped simulation body with explicit combat state machine:
## MOVE, DASH, ATTACK, WEAVE, TWIN_WEAVE, HIT_STUN, DEAD.
## Integrates taijutsu, ChakraBar, static-button jutsu casting (LB/RB, Q/E, 1/2),
## WeaveInput -> ChakraWordMatcher -> ChakraWordState nature buffs,
## Shinobi animations, nature recoloring, and overhead weave sign display.

enum State { MOVE, DASH, ATTACK, WEAVE, TWIN_WEAVE, HIT_STUN, DEAD }

const MAX_ACTIVE_JUTSU_SLOTS := 2

signal state_changed(new_state: State, previous_state: State)
signal dash_started
signal dash_finished
## T-078: a skid stop began (after a standing dash, or letting go of a full run).
signal skid_started(from_dash: bool)
## T-078: the run started from a standstill (the launch).
signal run_launched
signal health_changed(current: float, maximum: float)
signal chakra_changed(current: float, maximum: float)
signal chakra_spent(amount: float)
signal chakra_insufficient(cost: float)
signal nature_changed(new_nature: Nature)
signal carried_jutsu_changed(jutsu_list: Array[JutsuDef])
signal move_started(move: TaijutsuMove)
signal move_hit(move: TaijutsuMove, target: Node3D, chakra_gain: float)
signal confirmed_contact(event: Dictionary)
signal jutsu_cast_succeeded(jutsu: JutsuDef, cast: JutsuCast)
signal jutsu_slot_cast(slot_index: int, jutsu: JutsuDef)
signal jutsu_fizzled(weave: WeaveResult, reason: StringName)
signal chakra_word_changed(word: ChakraWordDef, empowered: bool, remaining: float, duration: float)
signal chakra_word_activated(word: ChakraWordDef, empowered: bool)
signal available_chakra_words_changed(words: Array[ChakraWordDef])
signal infusion_changed(remaining: float)
signal died

@export_group("Movement & Dash")
@export var move_speed: float = 6.0
@export var weave_move_scale: float = 0.78
## T-060: near-instant locomotion acceleration (~2.4 frames to full speed at 6 m/s); attack momentum stays separate.
@export var acceleration: float = 150.0
@export var gravity: float = 24.0
@export var aim_deadzone: float = 0.2
## Optional camera-relative control frame; the fixed-camera arena uses zero yaw.
@export var control_yaw: float = 0.0
@export var dash_distance: float = 4.0
@export var dash_duration: float = 0.16
## Time from one dash press until the next dash is allowed (includes the dash itself).
@export var dash_cooldown: float = 0.4
@export var dash_invulnerability_window: float = 0.12
## T-078: a dash that ends with no stick input skids on to a stop (the `dash_land` clip). Speed
## falls linearly to zero over the duration. Any stick input, attack, weave or dash ends it.
@export var dash_slide_distance: float = 0.9
@export var dash_slide_duration: float = 0.24
## T-078: letting go of the stick at full run skids to a stop the same way (bounding off, then
## braking hard). Only after a real run: at least this fast, for at least this long.
@export var run_skid_enabled: bool = true
@export var run_slide_distance: float = 0.6
@export var run_slide_duration: float = 0.2
@export var run_skid_min_speed: float = 4.5
@export var run_skid_min_time: float = 0.18
## An analog stick springs back to centre over a few frames when let go. Below this tilt it counts
## as released; a grace window remembers the run through those frames.
@export_range(0.05, 0.9, 0.01) var run_release_threshold: float = 0.4
@export var run_release_grace: float = 0.12
## During a skid, only a push harder than this cancels it (stick overshoot and drift don't).
@export_range(0.05, 1.0, 0.01) var skid_cancel_threshold: float = 0.55
## T-078: starting to run from (nearly) a standstill plays the launch: load low, explode off the
## back foot, with a smoke kick. Visual only; movement already reaches full speed in ~2 frames.
@export var run_launch_enabled: bool = true
@export var run_launch_max_speed: float = 1.5
## T-078: purple smoke puff and ghost trail. Shared through the preload cache (lab and F2 edits apply live).
@export var dash_vfx_profile: DashVfxProfile = preload("res://render/vfx/default_dash_vfx_profile.tres")

@export_group("Combat")
## Torus melee slash effect. Off until a better slash design lands (T-038).
@export var slash_vfx_enabled: bool = false
@export var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
@export var max_health: float = 100.0
@export var hit_stun_duration: float = 0.24
@export var knockback_drag: float = 22.0
@export var taijutsu_style: TaijutsuStyle = preload("res://data/taijutsu/wind_step.tres")
@export var nature: Nature = preload("res://data/natures/ember.tres")
@export var carried_jutsu: Array[JutsuDef] = [
	preload("res://data/jutsu/wall.tres"),
	preload("res://data/jutsu/infusion.tres"),
]
@export var chakra_word_library: Array[ChakraWordDef] = [
	preload("res://data/chakra_words/ember_detonation.tres"),
	preload("res://data/chakra_words/tide_abyssal_cleave.tres"),
	preload("res://data/chakra_words/spark_volt_velocity.tres"),
	preload("res://data/chakra_words/stone_iron_bastion.tres"),
	preload("res://data/chakra_words/gale_rending_squall.tres"),
]
@export var jutsu_rank: int = 1
@export var enable_player_input: bool = true

@export_group("Melee aim assist (T-065)")
## Player setting (accessibility): turns melee assist and its startup pull off entirely.
@export var aim_assist_enabled: bool = true
## Player setting (accessibility): 0 keeps the requested direction, 1 snaps fully onto the
## target. Also scales each move's magnetism pull. Cone and range live on the TaijutsuStyle.
@export_range(0.0, 1.0, 0.05) var aim_assist_strength: float = 0.75

var state: State = State.MOVE
var health: float = 100.0
var heading: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3.FORWARD
var aim: Vector3 = Vector3.FORWARD
var is_dashing: bool = false

var infusion: InfusionState = InfusionState.new()
var chakra_word: ChakraWordState = ChakraWordState.new()
var _casting: bool = false
var _limb_trail: MeshInstance3D
var _trail_timer: float = 0.0
var _buff_aura_mesh: MeshInstance3D
var _buff_aura_mat: StandardMaterial3D
var chakra_bar: ChakraBar = ChakraBar.new()
var taijutsu: TaijutsuRouter = TaijutsuRouter.new()

var _feedback: ImpactFeedback
var _strike_aim: Vector3 = Vector3.FORWARD
## T-065: this strike's magnetism pull (meters) and how much of it has been travelled.
var _strike_pull: float = 0.0
var _pull_applied: float = 0.0
var _dash_remaining: float = 0.0
var _dash_elapsed: float = 0.0
var _cooldown_remaining: float = 0.0
var _dash_direction: Vector3 = Vector3.ZERO
var _slide_remaining: float = 0.0
var _slide_duration: float = 0.0
var _slide_peak: float = 0.0
var _slide_direction: Vector3 = Vector3.ZERO
var _run_time: float = 0.0
var _since_run: float = 0.0
var _run_direction: Vector3 = Vector3.ZERO
var _was_moving: bool = false
var dash_vfx: DashVfx
var _hit_stun_remaining: float = 0.0
var time_scale_channel := TimeScaleChannel.new()
var _impulse: Vector3 = Vector3.ZERO
var _mouse_aim_active: bool = true
var _await_aim_neutral: bool = false
var _hit_targets_this_swing: Dictionary[int, bool] = {}
var _slash_mesh: MeshInstance3D
var _slash_mat: StylizedMaterial
var _slash_timer: float = 0.0
var _slash_duration: float = 0.12

@onready var visual: Node3D = $Visual
@onready var shinobi_model: Node3D = $Visual/ShinobiMage
@onready var weave_input: WeaveInput = $WeaveInput
@onready var jutsu_spawner: JutsuSpawner = $JutsuSpawner
@onready var nature_renderer: ShinobiNatureRenderer = $ShinobiNatureRenderer
@onready var animator: PlayerAnimator = $PlayerAnimator
@onready var overhead_weave: OverheadWeaveDisplay = $OverheadWeaveDisplay


func _ready() -> void:
	GameInput.ensure_actions()
	infusion.changed.connect(func(remaining: float) -> void: infusion_changed.emit(remaining))
	chakra_word.changed.connect(func(word: ChakraWordDef, empowered: bool, remaining: float, duration: float) -> void:
		chakra_word_changed.emit(word, empowered, remaining, duration))
	chakra_word.activated.connect(func(word: ChakraWordDef, empowered: bool) -> void:
		chakra_word_activated.emit(word, empowered))
	health = maxf(1.0, max_health)

	chakra_bar.changed.connect(func(cur: float, maximum: float) -> void: chakra_changed.emit(cur, maximum))
	chakra_bar.spent.connect(func(amount: float) -> void: chakra_spent.emit(amount))
	chakra_bar.insufficient.connect(func(cost: float) -> void: chakra_insufficient.emit(cost))

	taijutsu.set_style(taijutsu_style)
	taijutsu.move_started.connect(_on_taijutsu_move_started)
	taijutsu.active_started.connect(_on_taijutsu_active_started)
	taijutsu.active_ended.connect(_on_taijutsu_active_ended)
	taijutsu.move_finished.connect(_on_taijutsu_move_finished)

	if weave_input != null:
		weave_input.weave_started.connect(_on_weave_started)
		weave_input.sign_added.connect(_on_weave_sign_added)
		weave_input.weave_released.connect(_on_weave_released)
		weave_input.weave_cancelled.connect(_on_weave_cancelled)

	if jutsu_spawner != null and jutsu_spawner.world == null:
		jutsu_spawner.world = get_parent()

	if animator != null:
		animator.nature_renderer = nature_renderer
		animator.bind_model(shinobi_model)

	_feedback = ImpactFeedback.new()
	_feedback.profile = feedback_profile
	add_child(_feedback)
	_build_slash_vfx()
	_build_buff_aura_vfx()
	dash_vfx = DashVfx.new()
	dash_vfx.name = "DashVfx"
	add_child(dash_vfx)
	dash_vfx.setup(self, shinobi_model, dash_vfx_profile)
	set_nature(nature)
	health_changed.emit(health, max_health)
	chakra_changed.emit(chakra_bar.current, chakra_bar.maximum)
	carried_jutsu_changed.emit(carried_jutsu)
	available_chakra_words_changed.emit(available_chakra_words())
	if animator != null:
		animator.play_locomotion(false)


func _unhandled_input(event: InputEvent) -> void:
	if not enable_player_input:
		return
	if event is InputEventMouseMotion:
		_mouse_aim_active = true
		_await_aim_neutral = false
	elif event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if motion.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y] and absf(motion.axis_value) > aim_deadzone:
			_mouse_aim_active = false


func _physics_process(delta: float) -> void:
	step_simulation(delta, true)


## Advances one physics step. Lab fast-forward substeps pass poll_actions = false after substep 0
## so single button presses are never consumed or double-buffered across substeps.
func step_simulation(delta: float, poll_actions: bool = true) -> void:
	_update_slash_vfx(delta)
	_update_limb_trail(delta)
	_update_buff_aura_vfx(delta)
	if state == State.DEAD:
		if animator != null:
			animator.tick(delta)
		_apply_gravity_and_slide(delta, Vector3.ZERO, 1.0)
		return

	var frame_delta: float = delta
	var rate: float = time_scale_channel.advance(delta)
	delta *= rate
	if animator != null:
		animator.tick(delta)
	_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
	chakra_bar.advance(delta)
	infusion.advance(delta)
	chakra_word.advance(delta)

	if enable_player_input:
		var movement: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		heading = Vector3(movement.x, 0.0, movement.y).rotated(Vector3.UP, control_yaw)
		# Aim locks while weaving (design 01-combat-and-magic.md §1).
		if state != State.WEAVE and state != State.TWIN_WEAVE:
			_update_aim()
		if poll_actions:
			var was_dashing: bool = is_dashing
			_poll_combat_inputs()
			if is_dashing and not was_dashing:
				rate = 1.0
				delta = frame_delta
	else:
		heading = Vector3.ZERO

	if delta <= 0.0:
		return

	_update_attack_context()
	taijutsu.advance(delta * chakra_word.attack_speed_multiplier())

	var desired: Vector3 = Vector3.ZERO
	var speed_mult: float = chakra_word.move_speed_multiplier()
	match state:
		State.MOVE:
			_check_run_skid(delta)
			_check_run_launch()
			var slide: Vector3 = _slide_velocity(delta)
			# T-078: while skidding, a stick drifting back to centre (or overshooting past it)
			# neither steers, turns nor cancels; only a deliberate push does (_slide_velocity).
			var steering: bool = not heading.is_zero_approx() and slide.is_zero_approx()
			if steering:
				facing = heading.normalized()
			desired = slide if not slide.is_zero_approx() else heading * move_speed * speed_mult
			if animator != null:
				animator.play_locomotion(steering)
				# T-059: the run's planted feet match the ground speed (analog tilt, acceleration).
				animator.set_locomotion_speed(Vector2(velocity.x, velocity.z).length())
		State.DASH:
			var step_time: float = minf(delta, _dash_remaining)
			var speed: float = dash_distance / maxf(dash_duration, 0.001)
			desired = _dash_direction * speed * step_time / maxf(delta, 0.0001)
			_dash_remaining -= step_time
			_dash_elapsed += step_time
		State.ATTACK:
			# Left stick during a chain steers the next strike (clamped by its pivot_degrees).
			if not heading.is_zero_approx():
				facing = heading.normalized()
			desired = _strike_aim * (taijutsu.travel_delta + _pull_delta()) / maxf(delta, 0.000001)
			if animator != null:
				animator.sync_move(taijutsu.current_move, taijutsu.move_elapsed, delta)
			if taijutsu.is_active():
				_check_melee_hits()
		State.WEAVE:
			if not heading.is_zero_approx():
				facing = heading.normalized()
			desired = heading * move_speed * weave_move_scale * speed_mult
			if animator != null:
				animator.update_weave_locomotion(not heading.is_zero_approx(), Vector2(velocity.x, velocity.z).length())
		State.TWIN_WEAVE:
			desired = Vector3.ZERO
			if animator != null:
				animator.play_weave(true)
		State.HIT_STUN:
			_hit_stun_remaining -= delta
			desired = Vector3.ZERO
			if _hit_stun_remaining <= 0.0:
				_set_state(State.MOVE)

	_apply_gravity_and_slide(delta, desired, rate)

	if state == State.DASH and _dash_remaining <= 0.0:
		is_dashing = false
		velocity.x = 0.0
		velocity.z = 0.0
		_set_state(State.MOVE)
		# A stick springing back to centre still counts as let go (analog release).
		var holding: bool = heading.length() >= run_release_threshold
		if animator != null and holding:
			animator.play_dash_exit(true)
		if not holding:
			start_skid(_dash_direction, dash_slide_distance, dash_slide_duration, true)
		dash_finished.emit()

	var display_facing: Vector3 = _visual_facing()
	if visual != null and not display_facing.is_zero_approx():
		visual.rotation.y = atan2(display_facing.x, display_facing.z)


func set_nature(new_nature: Nature) -> void:
	if nature != new_nature:
		infusion.clear()
		chakra_word.clear()
	nature = new_nature
	if animator != null and nature != null:
		animator.apply_nature(nature)
	var eff_col: Color = nature.effect_color if nature != null else Color(0.7, 0.75, 0.8)
	if overhead_weave != null:
		overhead_weave.set_effect_color(eff_col)
	if _slash_mat != null:
		_slash_mat.base_color = eff_col
		_slash_mat.emission_color = eff_col
	if nature != null:
		nature_changed.emit(nature)
	available_chakra_words_changed.emit(available_chakra_words())


func available_chakra_words() -> Array[ChakraWordDef]:
	return ChakraWordMatcher.words_for_nature(nature, chakra_word_library)


func set_carried_jutsu(list: Array[JutsuDef]) -> void:
	carried_jutsu = list.slice(0, MAX_ACTIVE_JUTSU_SLOTS)
	carried_jutsu_changed.emit(carried_jutsu)


func heal(amount: float) -> float:
	if state == State.DEAD or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var before: float = health
	health = minf(max_health, health + amount)
	var gained: float = health - before
	if gained > 0.0:
		health_changed.emit(health, max_health)
	return gained


func apply_style_profile(profile: VisualStyleProfile) -> void:
	if animator != null:
		animator.apply_style_profile(profile)


func start_dash() -> bool:
	if state == State.DEAD or state == State.HIT_STUN:
		return false
	if is_dashing or _cooldown_remaining > 0.0 or dash_duration <= 0.0:
		return false
	if state == State.ATTACK and not taijutsu.can_dash_cancel():
		return false

	# T-060: Dash cancels attack startup, active frames, recovery, hit-stop, or active weaves for free.
	clear_impact_slowdown()
	_hit_targets_this_swing.clear()
	_slash_timer = 0.0
	if _slash_mesh != null:
		_slash_mesh.visible = false
	_trail_timer = 0.0
	if _limb_trail != null:
		_limb_trail.visible = false
	if state == State.WEAVE or state == State.TWIN_WEAVE:
		_end_weave_state(true)
	taijutsu.cancel_all()

	var fallback_dir: Vector3 = facing.normalized() if not facing.is_zero_approx() else aim.normalized()
	_dash_direction = heading.normalized() if not heading.is_zero_approx() else fallback_dir
	if not _dash_direction.is_zero_approx():
		facing = _dash_direction
		if visual != null:
			visual.rotation.y = atan2(facing.x, facing.z)
	_dash_remaining = dash_duration
	_dash_elapsed = 0.0
	_cooldown_remaining = maxf(dash_cooldown, dash_duration)
	is_dashing = true
	_set_state(State.DASH)
	if animator != null:
		animator.play_dash(dash_duration)
	dash_started.emit()
	return true


func is_invulnerable() -> bool:
	return is_dashing and _dash_elapsed < dash_invulnerability_window


func take_hit(hit: Dictionary) -> void:
	if state == State.DEAD or is_invulnerable():
		return
	clear_impact_slowdown()
	if _feedback != null:
		_feedback.received(hit)
	var dmg: float = Hit.damage_of(hit) * chakra_word.damage_taken_multiplier()
	if is_finite(dmg) and dmg > 0.0:
		health = maxf(0.0, health - dmg)
		health_changed.emit(health, max_health)

	var kb: Vector3 = Hit.knockback_of(hit)
	if kb.is_finite():
		var kb_scale: float = 0.45 if chakra_word.has_poise_armor() else 1.0
		_impulse += Vector3(kb.x, 0.0, kb.z) * kb_scale

	if health <= 0.0:
		_end_weave_state(true)
		infusion.clear()
		chakra_word.clear()
		taijutsu.cancel_all()
		is_dashing = false
		_set_state(State.DEAD)
		if animator != null:
			animator.play_death()
		if _feedback != null:
			_feedback.reset()
		died.emit()
		return

	# Earth's Iron Bastion poise armor resists hit-stun (twin weave still breaks on hit).
	if state == State.WEAVE or state == State.TWIN_WEAVE:
		_end_weave_state(true)
	if chakra_word.has_poise_armor():
		return
	taijutsu.cancel_all()
	is_dashing = false
	_hit_stun_remaining = hit_stun_duration
	_set_state(State.HIT_STUN)
	if animator != null:
		animator.play_hit()


func trigger_light_attack() -> bool:
	if state == State.DEAD or state == State.HIT_STUN or state == State.WEAVE or state == State.TWIN_WEAVE:
		return false
	if state == State.DASH:
		return false
	_update_attack_context()
	return taijutsu.press_light()


func trigger_heavy_press() -> bool:
	if state == State.DEAD or state == State.HIT_STUN or state == State.WEAVE or state == State.TWIN_WEAVE:
		return false
	if state == State.DASH:
		return false
	_update_attack_context()
	return taijutsu.press_heavy()


func trigger_heavy_release() -> bool:
	# Heavy attacks start on press. Release never generates another strike.
	return false


## Resolves a finished hand-sign weave against the active nature's Chakra Words (T-072).
## Single weave activates the standard buff; Twin weave activates the Empowered tier.
func resolve_weave_result(result: WeaveResult) -> ChakraWordMatcher.Result:
	_end_weave_state(false)
	var matched: ChakraWordMatcher.Result = ChakraWordMatcher.match_weave(result, available_chakra_words())
	if state == State.DEAD or state == State.HIT_STUN or _casting:
		return ChakraWordMatcher.Result.new()
	match matched.outcome:
		ChakraWordMatcher.Outcome.MATCH:
			chakra_word.activate(matched.word, nature, matched.empowered)
			if animator != null:
				animator.play_cast_release()
			if overhead_weave != null:
				overhead_weave.flash_cast()
		ChakraWordMatcher.Outcome.FIZZLE:
			chakra_bar.fizzle()
			if overhead_weave != null:
				overhead_weave.flash_fizzle()
			jutsu_fizzled.emit(result, &"wrong_recipe")
		ChakraWordMatcher.Outcome.NONE:
			if overhead_weave != null:
				overhead_weave.cancel_weave()
	return matched


## Static-button jutsu casting (T-072): spends chakra and casts carried_jutsu[slot_index] immediately.
## Can cancel taijutsu recovery for snappy weaving between melee and jutsu.
func cast_jutsu_slot(slot_index: int) -> bool:
	if _casting or slot_index < 0 or slot_index >= mini(carried_jutsu.size(), MAX_ACTIVE_JUTSU_SLOTS):
		return false
	if state == State.DEAD or state == State.HIT_STUN or state == State.DASH or state == State.WEAVE or state == State.TWIN_WEAVE:
		return false
	if state == State.ATTACK:
		if not taijutsu.can_cancel():
			return false
		taijutsu.cancel_all()
		_set_state(State.MOVE)
	var jutsu: JutsuDef = carried_jutsu[slot_index]
	if jutsu == null or jutsu_spawner == null or jutsu.shape_scene == null:
		return false
	if jutsu.infusion != null and not jutsu.infusion.is_valid():
		return false
	var cost: float = jutsu.cost_at(jutsu_rank)
	if not is_finite(cost) or cost < 0.0:
		return false
	var cast: JutsuCast = JutsuCast.create(jutsu, nature, jutsu_rank)
	cast.aim = aim
	cast.origin = global_position + Vector3.UP * 0.9
	cast.caster = self
	if chakra_word.is_active():
		cast.chakra_word = chakra_word.active_word
		cast.chakra_word_empowered = chakra_word.empowered
	var shape: Node3D = jutsu_spawner.build(cast)
	if shape == null:
		return false
	_casting = true
	if not chakra_bar.spend(cost):
		shape.free()
		_casting = false
		return false
	jutsu_spawner.spawn_built(shape, cast)
	if animator != null:
		animator.play_cast_release()
	jutsu_slot_cast.emit(slot_index, jutsu)
	jutsu_cast_succeeded.emit(jutsu, cast)
	_casting = false
	return true


func activate_infusion(cast_nature: Nature, definition: InfusionDef) -> bool:
	return infusion.activate(cast_nature, definition)


## Explicit input priority (T-060 / T-072):
## 1. Lockouts (DEAD, HIT_STUN) block all actions.
## 2. Defensive cancel: DASH beats cast, weave, light, and heavy (cancels startup/active/recovery/hit-stop).
## 3. Active WEAVE / TWIN_WEAVE / DASH lock out jutsu & melee presses.
## 4. Static-button jutsu slots: JUTSU_1 (LB/Q/1) > JUTSU_2 (RB/E/2) beat melee strikes.
## 5. Offense: LIGHT > HEAVY (at most one melee action registers per tick).
func _poll_combat_inputs() -> void:
	if Input.is_action_just_pressed(GameInput.DASH):
		if start_dash():
			return
	if state == State.WEAVE or state == State.TWIN_WEAVE or state == State.DASH or state == State.HIT_STUN:
		return
	if Input.is_action_just_pressed(GameInput.JUTSU_1):
		if cast_jutsu_slot(0):
			return
	if Input.is_action_just_pressed(GameInput.JUTSU_2):
		if cast_jutsu_slot(1):
			return
	if Input.is_action_just_pressed(GameInput.LIGHT):
		trigger_light_attack()
		return
	if Input.is_action_just_pressed(GameInput.HEAVY):
		trigger_heavy_press()
		return
	if Input.is_action_just_released(GameInput.HEAVY):
		trigger_heavy_release()


func _apply_gravity_and_slide(delta: float, desired: Vector3, rate: float) -> void:
	_impulse = _impulse.move_toward(Vector3.ZERO, knockback_drag * delta)
	if state == State.DASH or state == State.ATTACK:
		velocity.x = desired.x
		velocity.z = desired.z
	else:
		var horizontal: Vector2 = Vector2(velocity.x, velocity.z).move_toward(Vector2(desired.x, desired.z), acceleration * delta)
		velocity.x = horizontal.x + _impulse.x * delta * 6.0
		velocity.z = horizontal.y + _impulse.z * delta * 6.0
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	# CharacterBody3D integrates with the engine physics delta.
	velocity *= rate
	move_and_slide()
	velocity /= rate


func clear_impact_slowdown() -> void:
	CombatFeedbackProfile.clear_impacts(time_scale_channel)
	time_scale_channel.clear(&"anticipation")


func is_in_hit_stop() -> bool:
	return CombatFeedbackProfile.has_impact(time_scale_channel)


func twin_weave_rate() -> float:
	return time_scale_channel.held_rate(&"twin_weave")


func apply_impact_slowdown(strength: CombatFeedbackProfile.Impact) -> void:
	feedback_profile.request_impact(time_scale_channel, strength)


func _check_melee_hits() -> void:
	var move: TaijutsuMove = taijutsu.current_move
	if move == null or not is_inside_tree():
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var strike_position: Vector3 = animator.strike_position(move.striking_bone) if animator != null else Vector3.INF
	var box_scale: float = taijutsu_style.hitbox_scale if taijutsu_style != null else 1.0
	var targets: Array[Node3D] = MeleeHitbox.query_enemies(space, global_position, _strike_aim, move, [get_rid()], strike_position, box_scale)
	for target: Node3D in targets:
		var tid: int = target.get_instance_id()
		if _hit_targets_this_swing.has(tid):
			continue
		var first_contact: bool = _hit_targets_this_swing.is_empty()
		_hit_targets_this_swing[tid] = true
		var position: Vector3 = animator.strike_position(move.striking_bone) if animator != null else target.global_position + Vector3.UP
		MeleeHitbox.deliver_move_hit(move, nature, target, _strike_aim, self, get_parent(), position, infusion)
		if chakra_word.is_active():
			ChakraWordEffects.on_attack_hit(chakra_word, move.damage, target, position, _strike_aim, self, get_parent())
		var heavy: bool = move.input == TaijutsuStyle.ComboInput.HEAVY
		var finisher: bool = heavy or move.knockback >= feedback_profile.heavy_knockback_threshold
		var color: Color = nature.effect_color if nature != null else Color(1.0, 0.85, 0.65)
		_feedback.contact(position, _strike_aim, finisher, color, move.hit_sound if first_contact else null, {
			ImpactFeedback.REACTION: move.reaction,
			ImpactFeedback.FAMILY: move.contact_family,
			ImpactFeedback.TARGET: target,
			ImpactFeedback.INFUSION: infusion.nature if infusion.is_active() else null,
			ImpactFeedback.DAMAGE: move.damage,
		})
		var strength: CombatFeedbackProfile.Impact = CombatFeedbackProfile.Impact.LIGHT
		if heavy:
			strength = CombatFeedbackProfile.Impact.HEAVY
		elif finisher:
			strength = CombatFeedbackProfile.Impact.FINISHER
		_apply_contact_slowdown(target, strength)
		confirmed_contact.emit({"position": position, "direction": _strike_aim, "heavy": heavy, "move": move, "target": target})
		var gain: float = chakra_bar.flow(move.chakra_flow, tid)
		move_hit.emit(move, target, gain)


func _apply_contact_slowdown(target: Node3D, strength: CombatFeedbackProfile.Impact) -> void:
	apply_impact_slowdown(strength)
	if target is Grunt and (target as Grunt).state != Grunt.State.DEAD:
		feedback_profile.request_impact((target as Grunt).time_scale_channel, strength)


func apply_jutsu_contact_slowdown(target: Node3D) -> void:
	_apply_contact_slowdown(target, CombatFeedbackProfile.Impact.JUTSU)


func _on_taijutsu_move_started(move: TaijutsuMove) -> void:
	var requested: Vector3 = melee_direction()
	var target_index: int = -1
	var positions: Array[Vector3] = _enemy_positions()
	if _assist_strength() > 0.0 and taijutsu_style != null:
		target_index = TaijutsuSelector.assist_target(global_position, requested, positions,
			taijutsu_style.assist_cone_degrees, taijutsu_style.assist_range)
		if target_index >= 0:
			requested = TaijutsuSelector.assist_direction(global_position, requested, positions[target_index], _assist_strength())
	if state == State.ATTACK:
		var angle: float = _strike_aim.signed_angle_to(requested, Vector3.UP)
		_strike_aim = _strike_aim.rotated(Vector3.UP, clampf(angle, -deg_to_rad(move.pivot_degrees), deg_to_rad(move.pivot_degrees)))
	else:
		_strike_aim = requested
	_strike_pull = 0.0
	_pull_applied = 0.0
	if target_index >= 0:
		var offset: Vector3 = positions[target_index] - global_position
		offset.y = 0.0
		_strike_pull = TaijutsuSelector.magnetism_pull(move, maxf(0.0, offset.dot(_strike_aim)), _assist_strength())
	# The character keeps facing where it last struck once the move ends.
	facing = _strike_aim
	if visual != null:
		visual.rotation.y = atan2(_strike_aim.x, _strike_aim.z)
	_hit_targets_this_swing.clear()
	_set_state(State.ATTACK)
	if animator != null:
		animator.play_move(move)
	if feedback_profile.enabled and feedback_profile.heavy_anticipation_enabled and move.input == TaijutsuStyle.ComboInput.HEAVY:
		time_scale_channel.play(&"anticipation", feedback_profile.heavy_anticipation_duration, feedback_profile.heavy_anticipation_curve)
	move_started.emit(move)


func _on_taijutsu_active_started(move: TaijutsuMove) -> void:
	time_scale_channel.clear(&"anticipation")
	if animator != null:
		animator.sync_move(move, move.startup, 0.0)
	_hit_targets_this_swing.clear()
	_trigger_slash_vfx(move)
	if infusion.is_active():
		_start_limb_trail(move)
	_check_melee_hits()


func _on_taijutsu_active_ended(_move: TaijutsuMove) -> void:
	pass


func _on_taijutsu_move_finished(_move: TaijutsuMove) -> void:
	if state == State.ATTACK:
		_set_state(State.MOVE)


func _on_weave_started(mode: int) -> void:
	if state == State.DEAD or state == State.HIT_STUN or state == State.DASH:
		return
	taijutsu.cancel_all()
	var is_twin: bool = (mode == WeaveResult.Mode.TWIN)
	chakra_bar.set_weaving(true)
	_set_state(State.TWIN_WEAVE if is_twin else State.WEAVE)
	time_scale_channel.clear(&"anticipation")
	time_scale_channel.clear(&"twin_weave")
	if is_twin and feedback_profile.enabled and feedback_profile.twin_weave_slow_enabled:
		time_scale_channel.set_rate(&"twin_weave", feedback_profile.twin_weave_rate)
	if animator != null:
		animator.play_weave(is_twin)
	if overhead_weave != null:
		overhead_weave.begin_weave(mode)


func _on_weave_sign_added(hand: int, sign_dir: int) -> void:
	if state != State.WEAVE and state != State.TWIN_WEAVE:
		return
	if state == State.WEAVE and animator != null:
		animator.play_weave_sign(sign_dir)
	if overhead_weave != null:
		overhead_weave.add_sign(hand, sign_dir)


func _on_weave_released(result: WeaveResult) -> void:
	if state != State.WEAVE and state != State.TWIN_WEAVE:
		return
	resolve_weave_result(result)


func _on_weave_cancelled() -> void:
	_end_weave_state(true)


func _end_weave_state(clear_display: bool) -> void:
	if state == State.WEAVE or state == State.TWIN_WEAVE:
		_await_aim_neutral = true
	chakra_bar.set_weaving(false)
	time_scale_channel.clear(&"twin_weave")
	if clear_display and overhead_weave != null:
		overhead_weave.cancel_weave()
	if state == State.WEAVE or state == State.TWIN_WEAVE:
		_set_state(State.MOVE)


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	var prev: State = state
	state = new_state
	if new_state != State.MOVE:
		_slide_remaining = 0.0
		_run_time = 0.0
		# Coming back from a dash, attack or weave never launches; it takes a neutral stick first.
		_was_moving = true
	_sync_weave_lock()
	state_changed.emit(new_state, prev)


func _update_aim() -> void:
	var stick: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", aim_deadzone)
	if not _mouse_aim_active:
		if _await_aim_neutral:
			if stick.is_zero_approx():
				_await_aim_neutral = false
			return
		if not stick.is_zero_approx():
			aim = Vector3(stick.x, 0.0, stick.y).normalized().rotated(Vector3.UP, control_yaw)
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var camera: Camera3D = vp.get_camera_3d()
	if camera == null:
		return
	var mouse: Vector2 = _get_viewport_mouse_pos(vp)
	var ground_plane: Plane = Plane(Vector3.UP, global_position.y)
	var intersection: Variant = ground_plane.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if intersection is Vector3:
		var direction: Vector3 = (intersection as Vector3) - global_position
		direction.y = 0.0
		if not direction.is_zero_approx():
			aim = direction.normalized()


## Melee strikes go where the character faces, unless the right stick is held right now.
## Mouse aim steers jutsu only, so keyboard players kick along their WASD facing.
func melee_direction() -> Vector3:
	if enable_player_input and not _await_aim_neutral:
		var stick: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", aim_deadzone)
		if not stick.is_zero_approx():
			return Vector3(stick.x, 0.0, stick.y).normalized().rotated(Vector3.UP, control_yaw)
	if not facing.is_zero_approx():
		return facing.normalized()
	return aim.normalized()


func _assist_strength() -> float:
	return clampf(aim_assist_strength, 0.0, 1.0) if aim_assist_enabled else 0.0


func _enemy_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node is Node3D and not node.is_queued_for_deletion():
			out.append((node as Node3D).global_position)
	return out


## This tick's share of the magnetism pull. It is spread over startup in step with the move's
## own travel_curve, so the pull only moves the character while the move itself steps.
func _pull_delta() -> float:
	var move: TaijutsuMove = taijutsu.current_move
	if move == null or is_zero_approx(_strike_pull):
		return 0.0
	var step: float = move.startup_travel()
	if step <= 0.001:
		return 0.0
	var progress: float = clampf(move.travel_at(minf(taijutsu.move_elapsed, move.startup)) / step, 0.0, 1.0)
	var target: float = _strike_pull * progress
	var delta_pull: float = target - _pull_applied
	_pull_applied = target
	return delta_pull


func _get_viewport_mouse_pos(vp: Viewport) -> Vector2:
	if vp is SubViewport:
		var parent_node: Node = vp.get_parent()
		if parent_node != null and parent_node.has_method("screen_to_world_viewport_pos"):
			var root_mouse: Vector2 = get_tree().root.get_mouse_position()
			return parent_node.call("screen_to_world_viewport_pos", root_mouse) as Vector2
	return vp.get_mouse_position()


func _build_slash_vfx() -> void:
	_slash_mesh = MeshInstance3D.new()
	_slash_mesh.name = "MeleeSlashVFX"
	var arc := TorusMesh.new()
	arc.inner_radius = 0.55
	arc.outer_radius = 0.92
	arc.rings = 16
	arc.ring_segments = 6
	_slash_mesh.mesh = arc
	_slash_mat = StylizedMaterial.new()
	_slash_mat.edge_strength = 0.0
	_slash_mat.rim_strength = 0.0
	_slash_mat.quantize_shadow_penumbra = false
	_slash_mat.emission_intensity = 2.6
	_slash_mesh.material_override = _slash_mat
	_slash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_slash_mesh.visible = false
	add_child(_slash_mesh)


func _trigger_slash_vfx(move: TaijutsuMove) -> void:
	if _slash_mesh == null or move == null:
		return
	var xform: Transform3D = MeleeHitbox.hitbox_transform(global_position, _strike_aim, move)
	_slash_mesh.global_transform = xform
	if animator != null:
		_slash_mesh.global_position = animator.strike_position(move.striking_bone)
	var radius_scale: float = maxf(move.hitbox_size.x, move.hitbox_size.z) * 0.55
	_slash_mesh.scale = Vector3(radius_scale, 0.42 if move.input == TaijutsuStyle.ComboInput.HEAVY else 0.25, radius_scale)
	if _slash_mat != null:
		_slash_mat.emission_intensity = 3.8 if (move.input == TaijutsuStyle.ComboInput.HEAVY) else 2.2
	_slash_duration = maxf(move.active + 0.06, 0.11)
	_slash_timer = _slash_duration
	_slash_mesh.visible = slash_vfx_enabled


func _update_slash_vfx(delta: float) -> void:
	if _slash_mesh == null or not _slash_mesh.visible:
		return
	_slash_timer -= delta
	if _slash_timer <= 0.0:
		_slash_mesh.visible = false
		return
	var frac: float = clampf(_slash_timer / maxf(_slash_duration, 0.01), 0.0, 1.0)
	_slash_mesh.rotate_y(delta * 14.0)
	if _slash_mat != null:
		_slash_mat.emission_intensity = 3.2 * frac


func set_taijutsu_style(style: TaijutsuStyle) -> void:
	if style == null or not style.validation_errors().is_empty():
		return
	taijutsu_style = style
	taijutsu.set_style(style)
	time_scale_channel.clear(&"anticipation")
	if state == State.ATTACK:
		_set_state(State.MOVE)

func _visual_facing() -> Vector3:
	if state == State.ATTACK:
		return _strike_aim
	if state == State.DASH and not _dash_direction.is_zero_approx():
		return _dash_direction
	return facing


func _update_attack_context() -> void:
	taijutsu.context_distance = -1.0
	if taijutsu_style == null or not is_inside_tree():
		return
	var best: float = taijutsu_style.context_range
	var attack_dir: Vector3 = _strike_aim if state == State.ATTACK else melee_direction()
	var threshold: float = cos(deg_to_rad(taijutsu_style.context_cone_degrees))
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if not node is Node3D or node.is_queued_for_deletion():
			continue
		var offset: Vector3 = (node as Node3D).global_position - global_position
		offset.y = 0.0
		var distance: float = offset.length()
		if distance <= best and (distance < 0.001 or offset.normalized().dot(attack_dir) >= threshold):
			best = distance
			taijutsu.context_distance = distance


func _start_limb_trail(move: TaijutsuMove) -> void:
	if _limb_trail == null:
		_limb_trail = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = infusion.definition.trail_size
		sphere.height = sphere.radius * 2.0
		_limb_trail.mesh = sphere
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.emission_enabled = true
		_limb_trail.material_override = material
		add_child(_limb_trail)
	var material: StandardMaterial3D = _limb_trail.material_override as StandardMaterial3D
	material.albedo_color = infusion.nature.effect_color
	material.emission = infusion.nature.effect_color
	_trail_timer = move.active + infusion.definition.trail_duration
	_limb_trail.visible = true

func _update_limb_trail(delta: float) -> void:
	if _limb_trail == null:
		return
	_trail_timer = maxf(0.0, _trail_timer - delta)
	_limb_trail.visible = _trail_timer > 0.0 and infusion.is_active() and taijutsu.is_attacking() and state == State.ATTACK
	if _limb_trail.visible and animator != null:
		_limb_trail.global_position = animator.strike_position(taijutsu.current_move.striking_bone)

func _build_buff_aura_vfx() -> void:
	_buff_aura_mesh = MeshInstance3D.new()
	_buff_aura_mesh.name = "ChakraWordAuraVFX"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.74
	torus.rings = 24
	torus.ring_segments = 6
	_buff_aura_mesh.mesh = torus
	_buff_aura_mat = StandardMaterial3D.new()
	_buff_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_buff_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_buff_aura_mat.emission_enabled = true
	_buff_aura_mat.emission_energy_multiplier = 2.0
	_buff_aura_mesh.material_override = _buff_aura_mat
	_buff_aura_mesh.position = Vector3(0.0, 0.08, 0.0)
	_buff_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_buff_aura_mesh.visible = false
	add_child(_buff_aura_mesh)


func _update_buff_aura_vfx(delta: float) -> void:
	if _buff_aura_mesh == null or _buff_aura_mat == null:
		return
	var active: bool = chakra_word.is_active() and state != State.DEAD
	_buff_aura_mesh.visible = active
	if not active:
		return
	var col: Color = chakra_word.nature.effect_color if chakra_word.nature != null else Color(0.8, 0.85, 1.0)
	var pulse: float = 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.008)
	var scale_mult: float = (1.18 if chakra_word.empowered else 1.0) * pulse
	_buff_aura_mesh.scale = Vector3(scale_mult, 0.35, scale_mult)
	_buff_aura_mesh.rotate_y(delta * (3.6 if chakra_word.empowered else 2.2))
	_buff_aura_mat.albedo_color = Color(col.r, col.g, col.b, 0.72 if chakra_word.empowered else 0.50)
	_buff_aura_mat.emission = col
	_buff_aura_mat.emission_energy_multiplier = 3.2 if chakra_word.empowered else 1.8


func _sync_weave_lock() -> void:
	if weave_input != null:
		weave_input.set_input_locked(state in [State.DASH, State.HIT_STUN, State.DEAD])


## T-078: skid to a stop along `direction`, covering `distance` over `duration` with speed falling
## linearly to zero. Plays the skid-stop clip and tells the VFX (skid puff). Stick input, attack,
## weave, dash or hit ends it at once, so control never waits.
func start_skid(direction: Vector3, distance: float, duration: float, from_dash: bool) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx() or duration <= 0.0:
		return
	_slide_direction = flat.normalized()
	_slide_duration = duration
	_slide_peak = 2.0 * distance / duration
	_slide_remaining = duration
	facing = _slide_direction
	# Carry straight into the skid so it doesn't stall for a frame at zero.
	velocity.x = _slide_direction.x * _slide_peak
	velocity.z = _slide_direction.z * _slide_peak
	if animator != null:
		animator.play_skid_stop()
	skid_started.emit(from_dash)


## A run released at speed skids to a stop instead of halting dead. Tracks the run while the stick
## is pushed, then fires as soon as the stick falls below the release tilt, using the remembered
## run (an analog stick decelerates the body on its way back to centre).
func _check_run_skid(delta: float) -> void:
	var ground_speed: float = Vector2(velocity.x, velocity.z).length()
	var pushed: bool = heading.length() >= run_release_threshold
	if pushed and ground_speed >= run_skid_min_speed and not is_sliding():
		_run_time += delta
		_since_run = 0.0
		_run_direction = Vector3(velocity.x, 0.0, velocity.z)
	else:
		_since_run += delta
		if _since_run > run_release_grace:
			_run_time = 0.0
	if pushed:
		return
	var ran: bool = _run_time >= run_skid_min_time and _since_run <= run_release_grace
	_run_time = 0.0
	if run_skid_enabled and ran and not is_sliding():
		start_skid(_run_direction, run_slide_distance, run_slide_duration, false)


func _slide_velocity(delta: float) -> Vector3:
	if _slide_remaining <= 0.0 or _slide_duration <= 0.0:
		return Vector3.ZERO
	if heading.length() > skid_cancel_threshold:
		_slide_remaining = 0.0
		return Vector3.ZERO
	var speed: float = _slide_peak * _slide_remaining / _slide_duration
	_slide_remaining = maxf(0.0, _slide_remaining - delta)
	return _slide_direction * speed


func is_sliding() -> bool:
	return _slide_remaining > 0.0


## Pressing off from a standstill launches the run (pose + smoke); never delays movement.
func _check_run_launch() -> void:
	var moving: bool = heading.length() >= run_release_threshold
	var starting: bool = moving and not _was_moving
	_was_moving = moving
	if not starting or not run_launch_enabled or is_sliding():
		return
	if Vector2(velocity.x, velocity.z).length() > run_launch_max_speed:
		return
	if animator != null:
		animator.play_run_launch()
	run_launched.emit()
