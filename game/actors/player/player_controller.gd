class_name PlayerController
extends CharacterBody3D
## Unsnapped simulation body with explicit combat state machine:
## MOVE, DASH, ATTACK, WEAVE, HIT_STUN, DEAD.
## Integrates taijutsu, ChakraBar, static-button jutsu casting (LB/RB, Q/E, 1/2),
## WeaveInput -> ChakraWordMatcher -> ChakraWordState nature buffs,
## Shinobi animations, nature recoloring, and overhead weave sign display.

enum State { MOVE, DASH, ATTACK, WEAVE, CHANNEL, RUSH, HIT_STUN, DEAD, JUMP }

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
signal style_changed(new_style: TaijutsuStyle)
signal carried_jutsu_changed(jutsu_list: Array[JutsuDef])
signal move_started(move: TaijutsuMove)
signal move_hit(move: TaijutsuMove, target: Node3D, chakra_gain: float)
## Every hit this player caused, after the enemy resolved it (docs/tech/combat-model.md §2).
## The enhancement rules (T-085) listen here. `result` uses HitResolution's keys.
signal hit_resolved(enemy: Node, hit: Dictionary, result: Dictionary)
signal confirmed_contact(event: Dictionary)
signal jutsu_cast_succeeded(jutsu: JutsuDef, cast: JutsuCast)
signal jutsu_slot_cast(slot_index: int, jutsu: JutsuDef)
signal jutsu_fizzled(weave: WeaveResult, reason: StringName)
signal chakra_word_changed(word: ChakraWordDef, empowered: bool, remaining: float, duration: float)
signal chakra_word_activated(word: ChakraWordDef, empowered: bool)
signal available_chakra_words_changed(words: Array[ChakraWordDef])
signal power_words_changed(words: Array[ChakraWordDef])
signal infusion_changed(remaining: float)
signal tool_changed(tool_id: StringName)
signal tool_ammo_changed(available: int, capacity: int)

signal jump_started
signal jump_landed

signal died

@export_group("Movement & Dash")
@export var jump_profile: PlayerJumpProfile = preload("res://data/player/jump.tres")
@export var move_speed: float = 9.0
@export var weave_move_scale: float = 0.78
## T-060: near-instant locomotion acceleration (~2.4 frames to full speed; T-114 scaled 150 -> 225 for 9 m/s); attack momentum stays separate.
@export var acceleration: float = 225.0
@export var gravity: float = 24.0
@export var movement_profile: CharacterMovementProfile = preload("res://data/movement/character_movement.tres")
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
@export var taijutsu_style: TaijutsuStyle = preload("res://data/taijutsu/gentle_palm.tres")
## Stable selection ID for T-082/T-083 to resolve to NinjaToolDef resources.
## T-120: the giant shuriken is dropped from play for now; set_ninja_tool still accepts it so
## its dormant code stays tested.
@export_enum("kunai", "shuriken", "sword") var ninja_tool: String = "kunai"
@export var nature: Nature = preload("res://data/natures/fire.tres")
@export var carried_jutsu: Array[JutsuDef] = []
@export var chakra_word_library: Array[ChakraWordDef] = [
	preload("res://data/chakra_words/fire_combustion.tres"),
	preload("res://data/chakra_words/water_chakra_flow.tres"),
	preload("res://data/chakra_words/lightning_overcharge.tres"),
	preload("res://data/chakra_words/stone_iron_bastion.tres"),
	preload("res://data/chakra_words/gale_rending_squall.tres"),
	preload("res://data/chakra_words/power_might.tres"),
	preload("res://data/chakra_words/power_reach.tres"),
]
## Exported fizzle chakra penalty (open in design §11; 0 = free fizzle, 2 = small puff).
@export var weave_fizzle_cost: float = 2.0
@export var jutsu_rank: int = 1
@export var enable_player_input: bool = true

@export_group("Melee aim assist (T-065)")
## Player setting (accessibility): turns melee assist and its startup pull off entirely.
@export var aim_assist_enabled: bool = true
## Player setting (accessibility): 0 keeps the requested direction, 1 snaps fully onto the
## target. Also scales each move's magnetism pull. Cone and range live on the TaijutsuStyle.
## T-110 taijutsu strikes (moves with a pressure_reach) use the target lock instead: with
## assist enabled and strength above 0 they always face the locked enemy fully, and strength
## only scales their small startup pull. Disabled (or 0) means no lock and no pull; the strike
## still carries its full pressure reach in the requested direction.
@export_range(0.0, 1.0, 0.05) var aim_assist_strength: float = 0.75

@export_group("Melee target lock (T-110)")
## Height (meters above the feet) of the sight line that walls must not cross for a lock or a
## pressure hit, and of the ray that caps the strike's reach at a wall.
@export var pressure_sight_height: float = 0.9
## A limb closer than this (meters, horizontal) to the enemy's center lands the hit itself;
## farther away, the air carries it to the near side of the enemy's body.
@export var pressure_limb_contact: float = 0.6

var state: State = State.MOVE
var health: float = 100.0
var heading: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3.FORWARD
var aim: Vector3 = Vector3.FORWARD
var is_dashing: bool = false
var _jump_active: bool = false
var _jump_elapsed: float = 0.0
var _jump_height: float = 0.0
var _jump_peak: float = 0.0
var _jump_has_landed: bool = false

var infusion: InfusionState = InfusionState.new()
var chakra_word: ChakraWordState = ChakraWordState.new()
var _casting: bool = false
var _channel_shape: Node3D
var _channel_remaining: float = 0.0
var _channel_turn_rate: float = 2.2
var _channel_move_scale: float = 0.65
var _rush_shape: Node3D
var _limb_trail: MeshInstance3D
var _trail_timer: float = 0.0
var _buff_aura_mesh: MeshInstance3D
var _buff_aura_mat: StandardMaterial3D
var chakra_bar: ChakraBar = ChakraBar.new()
var taijutsu: ToolCombatRouter = ToolCombatRouter.new()
var tool_definition: NinjaToolDef
var tool_ammo: ToolAmmo = ToolAmmo.new()
var _tool_projectiles: Array[NinjaToolProjectile] = []
var _tool_combo_position: int = 0
var _blade_trails: Array[BladeSlashTrail] = []
var enhancement_rules: EnhancementRules
var _move_speed_multiplier: float = 1.0
var _attack_speed_multiplier: float = 1.0

@export var attack_slide_duration: float = 0.30
var _attack_slide_initial: Vector3 = Vector3.ZERO
var _attack_slide_elapsed: float = 0.0
var _attack_momentum_live: bool = false
var combat_voice: CombatVoice
var _feedback: ImpactFeedback
var _strike_aim: Vector3 = Vector3.FORWARD
## Per-segment displacement survives phase boundaries and buffered redirects within a tick.
var _attack_travel: Vector3 = Vector3.ZERO
## T-065: this strike's magnetism pull (meters) and how much of it has been travelled.
var _strike_pull: float = 0.0
var _pull_applied: float = 0.0
## T-110: where a pressure strike started (feet), its wall-capped reach, and its locked target.
var _strike_origin: Vector3 = Vector3.ZERO
var _strike_reach: float = 0.0
var _lock_target: Node3D
## T-120: the enemy the current throw snapped onto, or null.
var _throw_target: Node3D
## T-110: true from contact until the strike's air front has reached its reach.
var _pressure_live: bool = false
var transformation: EnhancementTransformation
var air_force_vfx: TaijutsuAirForceVfx
var _dash_remaining: float = 0.0
var _dash_elapsed: float = 0.0
var _cooldown_remaining: float = 0.0
var _dash_direction: Vector3 = Vector3.ZERO
var run_motion: RunMotion = RunMotion.new()
## Compatibility for the existing skid VFX; movement state is owned by RunMotion.
var _slide_direction: Vector3:
	get:
		return run_motion.slide_direction
var dash_vfx: DashVfx
var _hit_stun_remaining: float = 0.0
var time_scale_channel := TimeScaleChannel.new()
var _impulse: Vector3 = Vector3.ZERO
## One strike hits each enemy once (re-hit interval INF); one attack id per swing.
var _swing_hits := RehitTracker.new()
var _swing_attack_id: int = 0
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
	chakra_word.power_words_changed.connect(func(words: Array[ChakraWordDef]) -> void:
		power_words_changed.emit(words))
	chakra_bar.fizzle_cost = maxf(0.0, weave_fizzle_cost)
	health = maxf(1.0, max_health)

	chakra_bar.changed.connect(func(cur: float, maximum: float) -> void: chakra_changed.emit(cur, maximum))
	chakra_bar.spent.connect(func(amount: float) -> void: chakra_spent.emit(amount))
	chakra_bar.insufficient.connect(func(cost: float) -> void: chakra_insufficient.emit(cost))

	taijutsu.set_style(taijutsu_style)
	taijutsu.move_started.connect(_on_taijutsu_move_started)
	taijutsu.active_started.connect(_on_taijutsu_active_started)
	taijutsu.active_ended.connect(_on_taijutsu_active_ended)
	taijutsu.move_finished.connect(_on_taijutsu_move_finished)
	taijutsu.travel_advanced.connect(_on_attack_travel)
	taijutsu.can_start_tool = _can_start_tool_move
	tool_ammo.changed.connect(func(count: int, capacity: int) -> void: tool_ammo_changed.emit(count, capacity))
	set_ninja_tool(StringName(ninja_tool))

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
	combat_voice = CombatVoice.new()
	combat_voice.feedback = feedback_profile
	add_child(combat_voice)
	move_started.connect(func(_move: TaijutsuMove) -> void: combat_voice.attack())
	jutsu_cast_succeeded.connect(func(_jutsu: JutsuDef, _cast: JutsuCast) -> void: combat_voice.attack())
	enhancement_rules = EnhancementRules.new()
	enhancement_rules.name = "EnhancementRules"
	add_child(enhancement_rules)
	enhancement_rules.setup(self, chakra_word, chakra_bar)
	_build_slash_vfx()
	_build_buff_aura_vfx()
	air_force_vfx = TaijutsuAirForceVfx.new()
	air_force_vfx.name = "TaijutsuAirForceVfx"
	air_force_vfx.feedback_profile = feedback_profile
	add_child(air_force_vfx)
	dash_vfx = DashVfx.new()
	dash_vfx.name = "DashVfx"
	add_child(dash_vfx)
	dash_vfx.setup(self, shinobi_model, dash_vfx_profile)
	transformation = EnhancementTransformation.new()
	transformation.name = "EnhancementTransformation"
	add_child(transformation)
	transformation.setup(self)
	set_nature(nature)
	health_changed.emit(health, max_health)
	chakra_changed.emit(chakra_bar.current, chakra_bar.maximum)
	carried_jutsu_changed.emit(carried_jutsu)
	available_chakra_words_changed.emit(available_chakra_words())
	power_words_changed.emit(chakra_word.power_words())
	if animator != null:
		animator.play_locomotion(false)


func _physics_process(delta: float) -> void:
	step_simulation(delta, true)


func _exit_tree() -> void:
	_clear_tool_projectiles()


func _clear_tool_projectiles() -> void:
	for projectile: NinjaToolProjectile in _tool_projectiles:
		if is_instance_valid(projectile):
			tool_ammo.return_item(projectile.token)
			projectile.queue_free()
	_tool_projectiles.clear()


## Advances one physics step. Lab fast-forward substeps pass poll_actions = false after substep 0
## so single button presses are never consumed or double-buffered across substeps.
func step_simulation(delta: float, poll_actions: bool = true) -> void:
	if state != State.ATTACK:
		_attack_momentum_live = false
		_attack_slide_initial = Vector3.ZERO
	# The actor owns this clock so Shader Lab pause, speed and substeps also control tools.
	# Inventory and flight ignore local hit stop and attack-speed multipliers.
	tool_ammo.advance(delta)
	_update_tool_wire_input()
	for index: int in range(_tool_projectiles.size() - 1, -1, -1):
		var projectile: NinjaToolProjectile = _tool_projectiles[index]
		if not is_instance_valid(projectile) or projectile.is_queued_for_deletion():
			_tool_projectiles.remove_at(index)
		else:
			projectile.step(delta)
	_update_slash_vfx(delta)
	_update_limb_trail(delta)
	if air_force_vfx != null:
		air_force_vfx.advance(delta * effective_attack_playback_rate())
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
	if enhancement_rules != null:
		enhancement_rules.step(delta)

	_sync_weave_lock()
	if enable_player_input and not menu_blocks_input():
		var movement: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		heading = Vector3(movement.x, 0.0, movement.y).rotated(Vector3.UP, movement_camera_yaw())
		# Aim locks while weaving (design 01-combat-and-magic.md §1).
		if state != State.WEAVE:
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
	# The chain's idle window only counts in Move (combat-model.md §5).
	if state == State.MOVE:
		taijutsu.advance_chain_clock(delta)
		if taijutsu.chain_idle_remaining <= 0.0:
			_tool_combo_position = 0
	# T-090 Overcharge sets the clamped playback rate; T-083 swing hits and travel follow it. The
	# input buffer stays on real time.
	var attack_rate: float = effective_attack_playback_rate()
	_swing_hits.advance(delta * attack_rate)
	_attack_travel = Vector3.ZERO
	taijutsu.held_tool_move = tool_definition.link_move if tool_definition != null and tool_definition.link_hold_spin else null
	taijutsu.held_duration_limit = tool_definition.link_hold_max_duration if tool_definition != null else INF
	taijutsu.hold_tool_active = enable_player_input and not menu_blocks_input() and Input.is_action_pressed(GameInput.TOOL_LINK)
	var was_attacking: bool = state == State.ATTACK
	taijutsu.advance(delta * attack_rate, delta)
	var momentum_travel: Vector3 = _advance_attack_slide(delta) if _attack_momentum_live else Vector3.ZERO

	_advance_jump(delta)
	var desired: Vector3 = Vector3.ZERO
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
			desired = slide if not slide.is_zero_approx() else heading * effective_move_speed()
			if animator != null:
				animator.play_locomotion(steering)
				# T-059: the run's planted feet match the ground speed (analog tilt, acceleration).
				animator.set_locomotion_speed(Vector2(velocity.x, velocity.z).length())
		State.JUMP:
			if not heading.is_zero_approx():
				facing = heading.normalized()
			desired = heading * effective_move_speed() * jump_profile.air_move_scale
			if animator != null:
				animator.sync_jump(_jump_elapsed, jump_profile, delta)
		State.DASH:
			var step_time: float = minf(delta, _dash_remaining)
			var speed: float = dash_distance / maxf(dash_duration, 0.001)
			desired = _dash_direction * speed * step_time / maxf(delta, 0.0001)
			_dash_remaining -= step_time
			_dash_elapsed += step_time
		State.ATTACK:
			# Left stick steers the next strike; the current strike remains committed.
			if not heading.is_zero_approx():
				facing = heading.normalized()
			desired = (momentum_travel + _attack_travel + _strike_aim * _pull_delta()) / maxf(delta, 0.000001)
			if animator != null:
				animator.sync_move(taijutsu.current_move, taijutsu.move_elapsed, delta * attack_rate)
				if taijutsu.is_active() and taijutsu.current_move == taijutsu.held_tool_move:
					animator.sync_tool_hold(tool_definition, taijutsu.held_elapsed)
			if taijutsu.is_active() or _pressure_live:
				_check_melee_hits()
			if air_force_vfx != null and air_force_vfx.move == taijutsu.current_move:
				air_force_vfx.set_time(taijutsu.move_elapsed - taijutsu.current_move.startup)
		State.WEAVE:
			if not heading.is_zero_approx():
				facing = heading.normalized()
			desired = heading * effective_move_speed() * weave_move_scale
			if animator != null:
				animator.update_weave_locomotion(not heading.is_zero_approx(), Vector2(velocity.x, velocity.z).length())
		State.CHANNEL:
			_channel_remaining = maxf(0.0, _channel_remaining - delta)
			if not heading.is_zero_approx():
				facing = _turn_facing_toward(facing, heading.normalized(), _channel_turn_rate * delta)
			desired = heading * effective_move_speed() * _channel_move_scale
			if animator != null:
				animator.play_channel_loop()
			if _channel_remaining <= 0.0 or _channel_shape == null or not is_instance_valid(_channel_shape):
				end_channel(_channel_shape)
		State.RUSH:
			desired = Vector3.ZERO
			if _rush_shape == null or not is_instance_valid(_rush_shape):
				end_rush(_rush_shape)
		State.HIT_STUN:
			_hit_stun_remaining -= delta
			desired = Vector3.ZERO
			if _hit_stun_remaining <= 0.0:
				_set_state(State.JUMP if _jump_active else State.MOVE)

	var completed_attack_travel: bool = state == State.MOVE and (was_attacking or not _attack_travel.is_zero_approx())
	if completed_attack_travel:
		desired = (_attack_travel + momentum_travel) / maxf(delta, 0.000001)
	if state != State.RUSH:
		_apply_gravity_and_slide(delta, desired, rate)
	if completed_attack_travel:
		# Retain only the eased run slide, never the authored lunge, on return to movement.
		var outgoing: Vector3 = _attack_slide_velocity()
		velocity.x = outgoing.x
		velocity.z = outgoing.z
		_attack_travel = Vector3.ZERO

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
	_update_blade_trails(delta)
	if visual != null and not display_facing.is_zero_approx():
		visual.rotation.y = atan2(display_facing.x, display_facing.z)
	if visual != null:
		visual.position.y = _jump_height


func set_nature(new_nature: Nature) -> void:
	if nature != new_nature:
		infusion.clear()
		chakra_word.clear()
		if enhancement_rules != null:
			enhancement_rules.reset()
	nature = new_nature
	var nature_loadout: Array[JutsuDef] = []
	if nature != null and nature.jutsu != null:
		nature_loadout.append(nature.jutsu)
	set_carried_jutsu(nature_loadout)
	if transformation != null:
		transformation.reset()
	var eff_col: Color = nature.effect_color if nature != null else Color(0.7, 0.75, 0.8)
	if overhead_weave != null:
		overhead_weave.set_effect_color(eff_col)
	if _slash_mat != null:
		_slash_mat.base_color = eff_col
		_slash_mat.emission_color = eff_col
	if nature != null:
		nature_changed.emit(nature)
	available_chakra_words_changed.emit(available_chakra_words())


## True while the nature's enhancement word is active: the same condition that recolours the
## model (EnhancementTransformation), so the nature's look and its hit effects always go together,
## including for natures that have no stack payoff yet (Wind, Earth).
func strikes_carry_nature() -> bool:
	if nature == null:
		return false
	if chakra_word != null and chakra_word.is_active():
		return true
	return enhancement_rules != null and enhancement_rules.active_definition() != null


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
	if _jump_active:
		return false
	if state == State.DEAD or state == State.HIT_STUN or state == State.RUSH:
		return false
	if is_dashing or _cooldown_remaining > 0.0 or dash_duration <= 0.0:
		return false
	if state == State.ATTACK and not taijutsu.can_dash_cancel():
		return false
	if _is_twin_spin() and taijutsu.phase != TaijutsuRouter.Phase.RECOVERY:
		return false

	# T-060 / T-086: Dash cancels attack startup, active frames, recovery, hit-stop, weaves, or channelled jutsu.
	clear_impact_slowdown()
	_swing_hits.reset()
	_slash_timer = 0.0
	if _slash_mesh != null:
		_slash_mesh.visible = false
	_trail_timer = 0.0
	if _limb_trail != null:
		_limb_trail.visible = false
	if state == State.WEAVE:
		_end_weave_state(true)
	if state == State.CHANNEL:
		_cancel_channel()
	taijutsu.cancel_all(true)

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
	if state == State.RUSH:
		return true
	if _is_twin_spin() and taijutsu.is_active():
		return true
	return is_dashing and _dash_elapsed < dash_invulnerability_window


## Enemies report every hit this player caused, after resolving it (HitResolution.report).
func on_hit_resolved(enemy: Node, hit: Dictionary, result: Dictionary) -> void:
	if enhancement_rules != null:
		enhancement_rules.on_hit_resolved(enemy, hit, result)
	hit_resolved.emit(enemy, hit, result)


## Stat-modifier hooks for enhancements (T-085, e.g. Lightning's Overcharge).
func set_move_speed_multiplier(multiplier: float, max_cap: float = INF) -> void:
	if not is_finite(multiplier):
		return
	var clamped: float = maxf(0.1, multiplier)
	if is_finite(max_cap) and max_cap > 0.0:
		clamped = minf(clamped, max_cap)
	_move_speed_multiplier = clamped


func set_attack_speed_multiplier(multiplier: float, max_cap: float = INF) -> void:
	if not is_finite(multiplier):
		return
	var clamped: float = maxf(0.1, multiplier)
	if is_finite(max_cap) and max_cap > 0.0:
		clamped = minf(clamped, max_cap)
	_attack_speed_multiplier = clamped


func reset_speed_multipliers() -> void:
	_move_speed_multiplier = 1.0
	_attack_speed_multiplier = 1.0


func move_speed_multiplier() -> float:
	return _move_speed_multiplier


func attack_speed_multiplier() -> float:
	return _attack_speed_multiplier


## Playback-rate cap applied under the uncapped attack-speed stat (T-090) so sakuga clips,
## contact timing, hit stop, and input buffering stay readable at high Charged enemy counts.
func effective_attack_playback_rate() -> float:
	if animator != null:
		return animator.clamp_attack_rate(_attack_speed_multiplier)
	return clampf(_attack_speed_multiplier, 0.1, 2.2)


func effective_move_speed() -> float:
	return move_speed * _move_speed_multiplier


func take_hit(hit: Dictionary) -> void:
	if state == State.DEAD or is_invulnerable():
		return
	clear_impact_slowdown()
	if _feedback != null:
		_feedback.received(hit)
	var dmg: float = Hit.damage_of(hit)
	if is_finite(dmg) and dmg > 0.0:
		if combat_voice != null:
			combat_voice.hurt(dmg)
		health = maxf(0.0, health - dmg)
		health_changed.emit(health, max_health)

	var kb: Vector3 = Hit.knockback_of(hit)
	if kb.is_finite():
		_impulse += Vector3(kb.x, 0.0, kb.z)

	if health <= 0.0:
		_reset_jump()
		_clear_tool_projectiles()
		_end_weave_state(true)
		_cancel_channel()
		infusion.clear()
		chakra_word.clear()
		if enhancement_rules != null:
			enhancement_rules.reset()
		taijutsu.cancel_all()
		is_dashing = false
		_set_state(State.DEAD)
		if animator != null:
			animator.play_death()
		if _feedback != null:
			_feedback.reset()
		died.emit()
		return

	if state == State.WEAVE:
		_end_weave_state(true)
	if state == State.CHANNEL:
		_cancel_channel()
	taijutsu.cancel_all()
	is_dashing = false
	_hit_stun_remaining = hit_stun_duration
	_set_state(State.HIT_STUN)
	if animator != null:
		animator.play_hit()


func trigger_light_attack() -> bool:
	if _jump_active:
		return false
	if state in [State.DEAD, State.HIT_STUN, State.WEAVE, State.DASH, State.CHANNEL, State.RUSH]:
		return false
	_update_attack_context()
	return taijutsu.press_light()


## Tool input refreshes the chain's idle window without advancing its position.
func note_tool_attack() -> void:
	taijutsu.note_attack_input()


func trigger_tool_link() -> bool:
	if not _can_use_tool() or tool_definition.link_move == null:
		return false
	if tool_definition.link_fan_count > 0 and tool_ammo.available() <= 0:
		return false
	var move: TaijutsuMove = tool_definition.link_move
	if not tool_definition.link_combo.is_empty():
		move = tool_definition.link_combo[_tool_combo_position % tool_definition.link_combo.size()]
	return taijutsu.request_tool(move)


func trigger_tool_throw() -> bool:
	if not _can_use_tool() or tool_definition.b_move == null or tool_ammo.available() <= 0:
		return false
	if tool_definition.b_action == NinjaToolDef.BAction.THROW and tool_definition.projectile_scene == null:
		return false
	return taijutsu.request_tool(tool_definition.b_move)


func _can_start_tool_move(move: TaijutsuMove) -> bool:
	if tool_definition == null:
		return false
	var spends_ammo: bool = move == tool_definition.b_move or (move == tool_definition.link_move and tool_definition.link_fan_count > 0)
	return not spends_ammo or tool_ammo.available() > 0


func _is_twin_spin() -> bool:
	return state == State.ATTACK and tool_definition != null and tool_definition.b_action == NinjaToolDef.BAction.TWIN_SPIN and taijutsu.current_move == tool_definition.b_move


func _update_tool_wire_input() -> void:
	# Read continuous input on every lab substep. The right stick is independent of movement
	# and committed attack aim. Keyboard equivalent: Ctrl + arrows.
	# Drop wire control in states that occupy both hands or disable control (HIT_STUN, WEAVE, CHANNEL, RUSH, DEAD).
	var wire_allowed: bool = state in [State.MOVE, State.ATTACK, State.DASH]
	var held: bool = enable_player_input and wire_allowed and Input.is_action_pressed(GameInput.WIRE) and not menu_blocks_input()
	var steering: Vector3 = Vector3.ZERO
	if held:
		var stick: Vector2 = Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
		var keys: Vector2 = Input.get_vector(GameInput.SIGN_LEFT, GameInput.SIGN_RIGHT, GameInput.SIGN_UP, GameInput.SIGN_DOWN)
		if not keys.is_zero_approx():
			stick = keys
		steering = Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, movement_camera_yaw())
	var wire_active: bool = false
	var wire_steer: Vector3 = Vector3.ZERO
	var active_shuriken: GiantShurikenProjectile = null
	for projectile: NinjaToolProjectile in _tool_projectiles:
		if is_instance_valid(projectile) and not projectile.is_queued_for_deletion() and projectile is GiantShurikenProjectile:
			var giant: GiantShurikenProjectile = projectile as GiantShurikenProjectile
			giant.set_wire_input(held, steering)
			if giant.is_wire_held():
				wire_active = true
				wire_steer = giant.wire_steering()
				active_shuriken = giant
	_sync_wire_hold_stance(wire_active, wire_steer, active_shuriken)


func _sync_wire_hold_stance(wire_active: bool, wire_steer: Vector3, active_shuriken: GiantShurikenProjectile) -> void:
	if animator == null or state != State.MOVE:
		return
	var steer_local: Vector2 = Vector2.ZERO
	if wire_active:
		var steer_world: Vector3 = wire_steer
		if steer_world.is_zero_approx() and active_shuriken != null:
			var to_tool: Vector3 = active_shuriken.global_position - global_position
			to_tool.y = 0.0
			if not to_tool.is_zero_approx():
				steer_world = to_tool.normalized()
		var fwd: Vector3 = facing.normalized() if not facing.is_zero_approx() else Vector3.FORWARD
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		steer_local = Vector2(steer_world.dot(right), steer_world.dot(fwd))
	var moving: bool = not heading.is_zero_approx()
	animator.update_wire_hold(wire_active, moving, Vector2(velocity.x, velocity.z).length(), steer_local)


## T-101: the returning giant shuriken reached the player. Draw it into the hand (then stow after
## ToolMount.stow_delay) and play the upper-body catch clip only when free in MOVE.
func on_giant_shuriken_caught() -> void:
	if state != State.MOVE:
		return
	var mount: ToolMount = get_node_or_null(^"ToolMount") as ToolMount
	if mount != null and mount.equipped() == &"giant_shuriken":
		mount.draw(&"giant_shuriken")
		mount.release()
	if animator != null:
		animator.play_giant_catch()


func _can_use_tool() -> bool:
	if _jump_active:
		return false
	return tool_definition != null and state in [State.MOVE, State.ATTACK]


func _spawn_tool_projectile(throw_direction: Vector3 = Vector3.ZERO) -> void:
	var item: int = tool_ammo.spend()
	if item < 0:
		return
	var projectile: NinjaToolProjectile = tool_definition.projectile_scene.instantiate() as NinjaToolProjectile
	if projectile == null:
		tool_ammo.return_item(item)
		return
	var committed: Vector3 = _strike_aim if throw_direction.is_zero_approx() else throw_direction
	projectile.setup(tool_definition, tool_ammo, item, self, committed)
	get_parent().add_child(projectile)
	projectile.set_physics_process(false)
	_tool_projectiles.append(projectile)
	projectile.global_position = global_position + Vector3.UP * tool_definition.projectile_height
	# T-097 / T-101: the throw releases the tool in the hand; it leaves from the hand at throw height.
	var mount: ToolMount = get_node_or_null(^"ToolMount") as ToolMount
	var thrown: StringName = mount.rig.ammo_piece if mount != null and mount.rig != null else &""
	if thrown != &"" and mount.is_drawn(thrown):
		var grip: Node3D = mount.socket(thrown, &"Grip")
		if grip != null:
			projectile.global_position = Vector3(grip.global_position.x, projectile.global_position.y, grip.global_position.z)
		var piece: ToolPiece = mount.rig.piece(thrown)
		projectile.set_visual(mount.detach(thrown, projectile), piece.flight_point_forward, piece.flight_spin)
	projectile.look_at(projectile.global_position + committed, Vector3.UP)
	if projectile.kunai_wire() != null:
		projectile.kunai_wire().restart()


func _throw_tool_fan() -> void:
	var count: int = mini(tool_definition.link_fan_count, tool_ammo.available())
	var spread: float = deg_to_rad(tool_definition.link_fan_spread_degrees)
	var mount: ToolMount = get_node_or_null(^"ToolMount") as ToolMount
	for index: int in count:
		# Each projectile gets a real model, its own token, and its own recharge timer.
		if mount != null and mount.rig != null:
			mount.draw(mount.rig.ammo_piece)
		var angle: float = lerpf(-spread * 0.5, spread * 0.5, float(index) / float(count - 1)) if count > 1 else 0.0
		_spawn_tool_projectile(_strike_aim.rotated(Vector3.UP, angle))


func _pull_stuck_kunai() -> void:
	var pulled: Array[int] = []
	for projectile: NinjaToolProjectile in _tool_projectiles:
		if not is_instance_valid(projectile) or projectile.is_queued_for_deletion() or not tool_ammo.is_spent(projectile.token):
			continue
		var host: Node3D = projectile.stuck_host()
		if not host is CharacterBody3D or pulled.has(host.get_instance_id()):
			continue
		pulled.append(host.get_instance_id())
		var offset: Vector3 = global_position - host.global_position
		offset.y = 0.0
		var distance: float = maxf(0.0, offset.length() - tool_definition.kunai_pull_melee_distance)
		# Sweep the enemy's actual body; a yank cannot teleport it through a wall.
		var before: Vector3 = host.global_position
		(host as CharacterBody3D).move_and_collide(offset.normalized() * distance)
		projectile.global_position += host.global_position - before


func deliver_tool_projectile_hit(tool: NinjaToolDef, target: Node3D, direction: Vector3, at: Vector3, attack_id: int) -> void:
	var hit: Dictionary = Hit.make(tool.projectile_damage, Vector3.ZERO, [], self,
		Element.Kind.NONE, at, Hit.HitClass.DIRECT, attack_id)
	hit[Hit.REACTION] = tool.projectile_reaction
	hit[Hit.DIRECTION] = direction
	hit[Hit.CONTACT_FAMILY] = &"tool"
	var enhancement: EnhancementDef = enhancement_rules.active_definition() if enhancement_rules != null else null
	if enhancement != null and enhancement.is_valid():
		hit[Hit.STACK] = enhancement.stack_id
		hit[Hit.STACK_DECAY] = enhancement.decay_time
		hit[Hit.STACK_COLOR] = enhancement.pip_color
	target.call("take_hit", hit)
	chakra_bar.flow(tool.projectile_chakra_flow, target.get_instance_id())
	if _feedback != null:
		var color: Color = nature.effect_color if nature != null else Color.WHITE
		var hit_sfx: AudioStream = tool.projectile_hit_sound if tool.projectile_hit_sound != null else (tool.link_move.hit_sound if tool.link_move != null else null)
		_feedback.contact(at, direction, false, color, hit_sfx, {
			ImpactFeedback.REACTION: tool.projectile_reaction,
			ImpactFeedback.TARGET: target,
			ImpactFeedback.DAMAGE: tool.projectile_damage,
			ImpactFeedback.FAMILY: &"tool",
			ImpactFeedback.ELEMENTAL: strikes_carry_nature(),
			ImpactFeedback.NATURE: nature,
		})
	_apply_contact_slowdown(target, CombatFeedbackProfile.Impact.LIGHT)


## Shared feedback hook for v0.5 jutsu and enhancement stack-3 payoffs (T-106).
func deliver_jutsu_feedback(target: Node3D, at: Vector3, direction: Vector3, damage: float, reaction: int = Hit.Reaction.STUN, apply_hit_stop: bool = true) -> void:
	if _feedback != null and is_instance_valid(target):
		var color: Color = nature.effect_color if nature != null else Color.WHITE
		_feedback.contact(at, direction, false, color, null, {
			ImpactFeedback.REACTION: reaction,
			ImpactFeedback.TARGET: target,
			ImpactFeedback.DAMAGE: damage,
			ImpactFeedback.ELEMENTAL: true,
			ImpactFeedback.NATURE: nature,
		})
	if apply_hit_stop and is_instance_valid(target):
		apply_jutsu_contact_slowdown(target)


## Resolves a finished hand-sign weave against the active nature's Chakra Words (T-072).
## Only right-hand single weaves are accepted in v0.5.
func resolve_weave_result(result: WeaveResult) -> ChakraWordMatcher.Result:
	_end_weave_state(false)
	if result.mode != WeaveResult.Mode.SINGLE:
		return ChakraWordMatcher.Result.new()
	var matched: ChakraWordMatcher.Result = ChakraWordMatcher.match_weave(result, available_chakra_words())
	if state == State.DEAD or state == State.HIT_STUN or _casting or _jump_active:
		return ChakraWordMatcher.Result.new()
	match matched.outcome:
		ChakraWordMatcher.Outcome.MATCH:
			chakra_word.activate(matched.word, nature, false)
			if animator != null:
				animator.play_cast_release()
			if overhead_weave != null:
				overhead_weave.flash_cast()
		ChakraWordMatcher.Outcome.FIZZLE:
			chakra_bar.fizzle_cost = maxf(0.0, weave_fizzle_cost)
			if weave_fizzle_cost > 0.0:
				chakra_bar.fizzle()
			if overhead_weave != null:
				overhead_weave.flash_fizzle()
			jutsu_fizzled.emit(result, &"wrong_recipe")
		ChakraWordMatcher.Outcome.NONE:
			if overhead_weave != null:
				overhead_weave.cancel_weave()
	return matched


## Static-button jutsu casting (T-072 / T-086): validates mode/target, spends chakra, consumes
## stored power words, and spawns carried_jutsu[slot_index]. Can cancel taijutsu recovery.
func cast_jutsu_slot(slot_index: int) -> bool:
	if _jump_active:
		return false
	if _casting or slot_index < 0 or slot_index >= mini(carried_jutsu.size(), MAX_ACTIVE_JUTSU_SLOTS):
		return false
	if state in [State.DEAD, State.HIT_STUN, State.DASH, State.WEAVE, State.CHANNEL, State.RUSH]:
		return false
	var jutsu: JutsuDef = carried_jutsu[slot_index]
	if jutsu == null or jutsu_spawner == null or jutsu.shape_scene == null:
		return false
	if jutsu.infusion != null and not jutsu.infusion.is_valid():
		return false
	var cost: float = jutsu.cost_at(jutsu_rank)
	if not is_finite(cost) or cost < 0.0:
		return false
	var cast: JutsuCast = JutsuCast.create(jutsu, nature, jutsu_rank)
	cast.aim = melee_direction()
	cast.origin = global_position + Vector3.UP * 0.9
	cast.caster = self
	if chakra_word.is_active():
		cast.chakra_word = chakra_word.active_word
		cast.chakra_word_empowered = false
	cast.apply_power_words(chakra_word.power_words(), chakra_word.max_power_word_multiplier)
	if jutsu.cast_mode == JutsuDef.CastMode.RUSH and not _has_rush_target(cast):
		return false
	if state == State.ATTACK and not taijutsu.can_cancel():
		return false
	var shape: Node3D = jutsu_spawner.build(cast)
	if shape == null:
		return false
	_casting = true
	if not chakra_bar.spend(cost):
		shape.free()
		_casting = false
		return false
	if state == State.ATTACK:
		# Casting keeps the chain's place (combat-model.md §5).
		taijutsu.cancel_all(true)
		_set_state(State.MOVE)
	chakra_word.consume_power_words()
	match jutsu.cast_mode:
		JutsuDef.CastMode.CHANNEL:
			_begin_channel(shape, jutsu)
		JutsuDef.CastMode.RUSH:
			_begin_rush(shape)
		_:
			if animator != null:
				animator.play_cast_start()
	jutsu_spawner.spawn_built(shape, cast)
	jutsu_slot_cast.emit(slot_index, jutsu)
	jutsu_cast_succeeded.emit(jutsu, cast)
	_casting = false
	return true


func _begin_channel(shape: Node3D, jutsu: JutsuDef) -> void:
	_channel_shape = shape
	_channel_remaining = maxf(0.05, jutsu.channel_duration)
	_channel_turn_rate = maxf(0.05, jutsu.channel_turn_rate)
	_channel_move_scale = clampf(jutsu.channel_move_scale, 0.0, 1.5)
	shape.tree_exiting.connect(func() -> void: end_channel(shape), CONNECT_ONE_SHOT)
	_set_state(State.CHANNEL)
	if animator != null:
		animator.play_channel_loop()


func end_channel(shape: Node3D = null) -> void:
	if shape != null and _channel_shape != null and shape != _channel_shape:
		return
	_channel_shape = null
	_channel_remaining = 0.0
	if state == State.CHANNEL:
		_set_state(State.MOVE)


func _cancel_channel() -> void:
	var active: Node3D = _channel_shape
	_channel_shape = null
	_channel_remaining = 0.0
	if active != null and is_instance_valid(active):
		if active.has_method(&"cancel_cast"):
			active.call(&"cancel_cast")
		else:
			active.queue_free()
	if state == State.CHANNEL:
		_set_state(State.MOVE)


func _begin_rush(shape: Node3D) -> void:
	_rush_shape = shape
	velocity = Vector3.ZERO
	shape.tree_exiting.connect(func() -> void: end_rush(shape), CONNECT_ONE_SHOT)
	_set_state(State.RUSH)
	if animator != null:
		animator.play_rush()


func set_rush_position(pos: Vector3, look_dir: Vector3 = Vector3.ZERO) -> void:
	if state != State.RUSH:
		return
	global_position = pos
	var flat := Vector3(look_dir.x, 0.0, look_dir.z)
	if not flat.is_zero_approx():
		facing = flat.normalized()


func end_rush(shape: Node3D = null) -> void:
	if shape != null and _rush_shape != null and shape != _rush_shape:
		return
	_rush_shape = null
	velocity = Vector3.ZERO
	if state == State.RUSH:
		_set_state(State.MOVE)


func _has_rush_target(cast: JutsuCast) -> bool:
	if not is_inside_tree() or cast == null or cast.jutsu == null:
		return false
	var max_range: float = maxf(0.5, cast.jutsu.rush_range * cast.range_scale())
	return not PlaceholderRushShape.find_targets(global_position, max_range, get_tree(), 1).is_empty()


static func _turn_facing_toward(current: Vector3, target: Vector3, max_radians: float) -> Vector3:
	var a := Vector3(current.x, 0.0, current.z)
	var b := Vector3(target.x, 0.0, target.z)
	if a.is_zero_approx():
		return b.normalized() if not b.is_zero_approx() else Vector3.FORWARD
	if b.is_zero_approx():
		return a.normalized()
	a = a.normalized()
	b = b.normalized()
	var angle: float = a.signed_angle_to(b, Vector3.UP)
	var step: float = clampf(angle, -maxf(0.0, max_radians), maxf(0.0, max_radians))
	return a.rotated(Vector3.UP, step).normalized()


func activate_infusion(cast_nature: Nature, definition: InfusionDef) -> bool:
	return infusion.activate(cast_nature, definition)


## Explicit input priority (T-060 / T-072):
## 1. Lockouts (DEAD, HIT_STUN) block all actions.
## 2. Defensive cancel: DASH beats cast, weave, light, and tool inputs (cancels startup/active/recovery/hit-stop).
## 3. Active WEAVE / DASH lock out jutsu & melee presses.
## 4. Static-button jutsu slots: JUTSU_1 (LB/Q/1) > JUTSU_2 (RB/E/2) beat melee strikes.
## 5. X > Y > B starts or buffers one attack.
func _poll_combat_inputs() -> void:
	if menu_blocks_input():
		return
	if Input.is_action_just_pressed(GameInput.DASH):
		if start_dash():
			return
	if Input.is_action_just_pressed(GameInput.JUMP) and start_jump():
		return
	if _jump_active:
		return
	if state in [State.WEAVE, State.DASH, State.HIT_STUN, State.CHANNEL, State.RUSH]:
		return
	if Input.is_action_just_pressed(GameInput.JUTSU_1):
		if cast_jutsu_slot(0):
			return
	if Input.is_action_just_pressed(GameInput.JUTSU_2):
		if cast_jutsu_slot(1):
			return
	if Input.is_action_just_pressed(GameInput.LIGHT):
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera is ThirdPersonCamera and (camera as ThirdPersonCamera).blocks_primary_click():
			return
		trigger_light_attack()
		return
	if Input.is_action_just_pressed(GameInput.TOOL_LINK):
		trigger_tool_link()
		return
	if Input.is_action_just_pressed(GameInput.TOOL_THROW):
		trigger_tool_throw()


func _apply_gravity_and_slide(delta: float, desired: Vector3, rate: float) -> void:
	_impulse = _impulse.move_toward(Vector3.ZERO, knockback_drag * delta)
	if state == State.DASH or state == State.ATTACK or (state == State.MOVE and not _attack_travel.is_zero_approx()):
		velocity.x = desired.x
		velocity.z = desired.z
	else:
		var horizontal: Vector3 = GroundMovement.accelerate(velocity, desired, acceleration, delta)
		velocity.x = horizontal.x + _impulse.x * delta * 6.0
		velocity.z = horizontal.z + _impulse.z * delta * 6.0
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	# CharacterBody3D integrates with the engine physics delta.
	velocity *= rate
	GroundMovement.slide(self, movement_profile, state not in [State.HIT_STUN, State.DEAD])
	velocity /= rate


func clear_impact_slowdown() -> void:
	CombatFeedbackProfile.clear_impacts(time_scale_channel)
	time_scale_channel.clear(&"anticipation")


func is_in_hit_stop() -> bool:
	return CombatFeedbackProfile.has_impact(time_scale_channel)


func twin_weave_rate() -> float:
	return 1.0 # Compatibility for enemy clocks; twin weave is retired.


func apply_impact_slowdown(strength: CombatFeedbackProfile.Impact) -> void:
	feedback_profile.request_impact(time_scale_channel, strength)


func _check_melee_hits() -> void:
	var move: TaijutsuMove = taijutsu.current_move
	if move == null or not is_inside_tree():
		return
	if tool_definition != null and move == tool_definition.b_move and tool_definition.b_action == NinjaToolDef.BAction.THROW:
		return # Throws release a projectile; they never also deal a melee hit.
	if tool_definition != null and move == tool_definition.link_move and tool_definition.link_fan_count > 0:
		return # The fan only deals projectile damage.
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var strike_position: Vector3 = animator.strike_position(move.striking_bone) if animator != null else Vector3.INF
	var box_scale: float = taijutsu_style.hitbox_scale if taijutsu_style != null else 1.0
	var boxes: Array[Dictionary] = []
	if taijutsu.is_active():
		boxes = MeleeHitbox.move_boxes(global_position, _strike_aim, move, strike_position, box_scale)
	if move.has_pressure() and _pressure_live:
		# T-110: the limb and its air pressure are one strike: one query, one hit per enemy.
		# The lane grows with the air front, so a far enemy is hit when the air arrives.
		var since_contact: float = taijutsu.move_elapsed - move.startup
		boxes.append(MeleeHitbox.pressure_box(_strike_origin, _strike_aim, move,
			minf(_strike_reach, move.pressure_extent(since_contact))))
		if move.pressure_front(since_contact) >= 1.0:
			_pressure_live = false
	var targets: Array[Node3D] = MeleeHitbox.query_boxes(space, boxes, [get_rid()])
	if _is_twin_spin():
		targets = _spin_targets(space)
	for target: Node3D in targets:
		if move.has_pressure() and not _line_clear(space, target):
			continue # Walls stop the air: no pressure hit through world geometry.
		var tid: int = target.get_instance_id()
		var first_contact: bool = not _swing_hits.has_hit_any()
		if not _swing_hits.try_hit(tid):
			continue
		var position: Vector3 = animator.strike_position(move.striking_bone) if animator != null else target.global_position + Vector3.UP
		if move.has_pressure():
			position = _pressure_contact_point(position, target)
		var active_enhancement: EnhancementDef = enhancement_rules.active_definition() if enhancement_rules != null else null
		MeleeHitbox.deliver_move_hit(move, nature, target, _strike_aim, self, get_parent(), position, infusion, _swing_attack_id, active_enhancement)
		var heavy: bool = move.input == TaijutsuStyle.ComboInput.HEAVY
		var finisher: bool = heavy or move.knockback >= feedback_profile.heavy_knockback_threshold
		var color: Color = nature.effect_color if nature != null else Color(1.0, 0.85, 0.65)
		_feedback.contact(position, _strike_aim, finisher, color, move.hit_sound if first_contact else null, {
			ImpactFeedback.REACTION: move.reaction,
			ImpactFeedback.FAMILY: move.contact_family,
			ImpactFeedback.TARGET: target,
			ImpactFeedback.INFUSION: infusion.nature if infusion.is_active() else null,
			ImpactFeedback.ELEMENTAL: strikes_carry_nature(),
			ImpactFeedback.NATURE: nature,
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


func _spin_targets(space: PhysicsDirectSpaceState3D) -> Array[Node3D]:
	var shape := CylinderShape3D.new()
	shape.radius = tool_definition.spin_radius
	shape.height = tool_definition.spin_height * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = global_position + Vector3.UP * tool_definition.spin_height
	query.collision_mask = JutsuShape.LAYER_ENEMIES
	var targets: Array[Node3D] = []
	for contact: Dictionary in space.intersect_shape(query, 64):
		var target: Node3D = contact["collider"] as Node3D
		if target != null and target.has_method("take_hit"):
			targets.append(target)
	return targets


func _apply_contact_slowdown(target: Node3D, strength: CombatFeedbackProfile.Impact) -> void:
	apply_impact_slowdown(strength)
	if target is Grunt and (target as Grunt).state != Grunt.State.DEAD:
		feedback_profile.request_impact((target as Grunt).time_scale_channel, strength)


func apply_jutsu_contact_slowdown(target: Node3D) -> void:
	_apply_contact_slowdown(target, CombatFeedbackProfile.Impact.JUTSU)


## Analytic integral of quadratic ease-out speed: independent of frame/attack rate.
func _advance_attack_slide(delta: float) -> Vector3:
	var duration: float = maxf(attack_slide_duration, 0.000001)
	var before: float = clampf(_attack_slide_elapsed / duration, 0.0, 1.0)
	_attack_slide_elapsed += delta
	var after: float = clampf(_attack_slide_elapsed / duration, 0.0, 1.0)
	return _attack_slide_initial * duration / 3.0 * (pow(1.0 - before, 3.0) - pow(1.0 - after, 3.0))


func _attack_slide_velocity() -> Vector3:
	var fraction: float = clampf(_attack_slide_elapsed / maxf(attack_slide_duration, 0.000001), 0.0, 1.0)
	return _attack_slide_initial * (1.0 - fraction) * (1.0 - fraction)


func _on_attack_travel(move: TaijutsuMove, distance: float) -> void:
	if tool_definition != null and move == tool_definition.b_move and tool_definition.b_action == NinjaToolDef.BAction.TWIN_SPIN:
		# Authored travel is normalized; the actual distance follows the current dash tuning.
		distance *= dash_distance * tool_definition.spin_dash_fraction / maxf(move.lunge, 0.000001)
	_attack_travel += _strike_aim * distance


func _on_taijutsu_move_started(move: TaijutsuMove) -> void:
	if state != State.ATTACK or not _attack_momentum_live:
		# Capture physical movement before aim assist commits the strike direction.
		_attack_slide_initial = Vector3(velocity.x, 0.0, velocity.z)
		_attack_slide_elapsed = 0.0
		_attack_momentum_live = true
	for trail: BladeSlashTrail in _blade_trails:
		trail.clear()
	if tool_definition != null and tool_definition.link_combo.has(move):
		_tool_combo_position = (tool_definition.link_combo.find(move) + 1) % tool_definition.link_combo.size()
	var requested: Vector3 = melee_direction()
	_strike_pull = 0.0
	_pull_applied = 0.0
	_strike_origin = global_position
	_strike_reach = 0.0
	_lock_target = null
	_throw_target = null
	_pressure_live = false
	if move.has_pressure():
		# T-110: pressure strikes lock the nearest eligible enemy and face it fully at start.
		_lock_target = _acquire_lock_target(move, requested)
		var to_target: Vector3 = Vector3.ZERO
		if _lock_target != null:
			to_target = _lock_target.global_position - global_position
			to_target.y = 0.0
			if not to_target.is_zero_approx():
				requested = to_target.normalized()
		_strike_aim = Vector3(requested.x, 0.0, requested.z).normalized() if not Vector3(requested.x, 0.0, requested.z).is_zero_approx() else Vector3.FORWARD
		_strike_reach = _clear_reach(_strike_aim, move.pressure_reach)
		if _lock_target != null:
			_strike_pull = TaijutsuSelector.pressure_pull(move, to_target.length(), _assist_strength())
	elif tool_definition != null and tool_definition.is_throw_move(move):
		# T-120: throws snap fully onto the best enemy in the tool's narrow aim cone; no step pull.
		_throw_target = _acquire_throw_target(requested)
		if _throw_target != null:
			var to_throw: Vector3 = _throw_target.global_position - global_position
			to_throw.y = 0.0
			if not to_throw.is_zero_approx():
				requested = to_throw
		requested.y = 0.0
		_strike_aim = requested.normalized() if not requested.is_zero_approx() else Vector3.FORWARD
	else:
		# Limb-only moves (ninja tools) keep the T-065 assist unchanged.
		var target_index: int = -1
		var positions: Array[Vector3] = _enemy_positions()
		if _assist_strength() > 0.0 and taijutsu_style != null:
			target_index = TaijutsuSelector.assist_target(global_position, requested, positions,
				taijutsu_style.assist_cone_degrees, taijutsu_style.assist_range)
			if target_index >= 0:
				requested = TaijutsuSelector.assist_direction(global_position, requested, positions[target_index], _assist_strength())
		_strike_aim = requested
		if target_index >= 0:
			var offset: Vector3 = positions[target_index] - global_position
			offset.y = 0.0
			_strike_pull = TaijutsuSelector.magnetism_pull(move, maxf(0.0, offset.dot(_strike_aim)), _assist_strength())
	# The character keeps facing where it last struck once the move ends.
	facing = _strike_aim
	if visual != null:
		visual.rotation.y = atan2(_strike_aim.x, _strike_aim.z)
	_swing_hits.reset()
	_swing_hits.interval = tool_definition.spin_rehit_interval if tool_definition != null and move == tool_definition.b_move and tool_definition.b_action == NinjaToolDef.BAction.TWIN_SPIN else INF
	if tool_definition != null and tool_definition.link_hold_spin and move == tool_definition.link_move:
		_swing_hits.interval = tool_definition.link_hold_rehit_interval
	_swing_attack_id = Hit.next_attack_id()
	_set_state(State.ATTACK)
	if animator != null:
		animator.play_move(move)
	if feedback_profile.enabled and feedback_profile.heavy_anticipation_enabled and move.input == TaijutsuStyle.ComboInput.HEAVY:
		time_scale_channel.play(&"anticipation", feedback_profile.heavy_anticipation_duration, feedback_profile.heavy_anticipation_curve)
	move_started.emit(move)


func _on_taijutsu_active_started(move: TaijutsuMove) -> void:
	time_scale_channel.clear(&"anticipation")
	if tool_definition != null and tool_definition.is_throw_move(move):
		_refresh_throw_aim()
	if tool_definition != null and move == tool_definition.link_move:
		if tool_definition.link_fan_count > 0:
			_throw_tool_fan()
			return
		if tool_definition.kunai_wire_pull:
			_pull_stuck_kunai()
	if tool_definition != null and move == tool_definition.b_move:
		if tool_definition.b_action == NinjaToolDef.BAction.THROW:
			_spawn_tool_projectile()
			return
		if tool_ammo.spend() < 0:
			taijutsu.cancel_all(true)
			_set_state(State.MOVE)
			return
	if animator != null:
		animator.sync_move(move, move.startup, 0.0)
	_swing_hits.reset()
	_trigger_slash_vfx(move)
	if infusion.is_active():
		_start_limb_trail(move)
	_pressure_live = move.has_pressure()
	if move.has_pressure() and air_force_vfx != null:
		var limb: Vector3 = animator.strike_position(move.striking_bone) if animator != null else global_position + Vector3.UP
		var tint: Color = nature.effect_color if nature != null else Color(0.95, 0.96, 0.93)
		air_force_vfx.trigger(move, limb, _strike_origin, _strike_aim, _strike_reach, tint, 1.0)
	_check_melee_hits()


func _on_taijutsu_active_ended(move: TaijutsuMove) -> void:
	if animator != null and tool_definition != null and move == tool_definition.link_move and tool_definition.link_hold_spin:
		animator.end_tool_hold()


func _on_taijutsu_move_finished(_move: TaijutsuMove) -> void:
	if state == State.ATTACK:
		_set_state(State.MOVE)


func _on_weave_started(_mode: int) -> void:
	if _jump_active:
		return
	if state in [State.DEAD, State.HIT_STUN, State.DASH, State.CHANNEL, State.RUSH]:
		return
	clear_impact_slowdown()
	_slash_timer = 0.0
	if _slash_mesh != null:
		_slash_mesh.visible = false
	_trail_timer = 0.0
	if _limb_trail != null:
		_limb_trail.visible = false
	taijutsu.cancel_all(true)
	chakra_bar.set_weaving(true)
	_set_state(State.WEAVE)
	time_scale_channel.clear(&"anticipation")
	time_scale_channel.clear(&"twin_weave")
	if animator != null:
		animator.play_weave(false)
	if overhead_weave != null:
		overhead_weave.begin_weave(WeaveResult.Mode.SINGLE)


func _on_weave_sign_added(hand: int, sign_dir: int) -> void:
	if state != State.WEAVE:
		return
	if state == State.WEAVE and animator != null:
		animator.play_weave_sign(sign_dir)
	if overhead_weave != null:
		overhead_weave.add_sign(hand, sign_dir)


func _on_weave_released(result: WeaveResult) -> void:
	if state != State.WEAVE:
		return
	resolve_weave_result(result)


func _on_weave_cancelled() -> void:
	_end_weave_state(true)


func _end_weave_state(clear_display: bool) -> void:
	chakra_bar.set_weaving(false)
	time_scale_channel.clear(&"twin_weave")
	if clear_display and overhead_weave != null:
		overhead_weave.cancel_weave()
	if state == State.WEAVE:
		_set_state(State.MOVE)


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	var prev: State = state
	state = new_state
	if new_state != State.ATTACK:
		for trail: BladeSlashTrail in _blade_trails:
			trail.clear()
	# A finished strike's air lingers briefly; an interrupted one fades out at once.
	if new_state != State.ATTACK:
		_pressure_live = false
	if air_force_vfx != null and new_state != State.ATTACK and new_state != State.MOVE:
		air_force_vfx.cancel()
	if new_state != State.MOVE:
		# Coming back from a dash, attack or weave never launches; it takes a neutral stick first.
		run_motion.cancel_action()
	else:
		# The chain's idle window starts when the last action ends.
		taijutsu.restart_chain_idle()
	_sync_weave_lock()
	state_changed.emit(new_state, prev)


func _update_aim() -> void:
	aim = melee_direction()


## Sample movement at move start, before this frame's facing update. Never read the right stick.
func melee_direction() -> Vector3:
	if enable_player_input:
		var stick: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if not stick.is_zero_approx():
			return Vector3(stick.x, 0.0, stick.y).normalized().rotated(Vector3.UP, movement_camera_yaw())
	if not facing.is_zero_approx():
		return facing.normalized()
	return Vector3.FORWARD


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


## T-110: the nearest lockable enemy in this strike's lock zones (front cone to the move's
## pressure_reach, full circle to lock_inner_fraction of it) with a clear line, or null.
## Aim assist off (or strength 0) means no lock: the strike goes where it was requested.
func _acquire_lock_target(move: TaijutsuMove, requested: Vector3) -> Node3D:
	if _assist_strength() <= 0.0 or not is_inside_tree() or move == null or not move.has_pressure():
		return null
	var candidates: Array[Node3D] = _lock_candidates()
	var positions: Array[Vector3] = []
	for node: Node3D in candidates:
		positions.append(node.global_position)
	var cone: float = taijutsu_style.lock_cone_degrees if taijutsu_style != null else 225.0
	var inner: float = taijutsu_style.lock_inner_fraction if taijutsu_style != null else 0.5
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var front: float = taijutsu_style.lock_front_degrees if taijutsu_style != null else 90.0
	var weight: float = taijutsu_style.lock_facing_weight if taijutsu_style != null else 1.0
	var index: int = TaijutsuSelector.lock_target(global_position, requested, positions, move.pressure_reach,
		cone, inner, func(i: int) -> bool: return _line_clear(space, candidates[i]), front, weight)
	return candidates[index] if index >= 0 else null


## T-120: the enemy a throw snaps onto: lockable, clear line, inside the tool's snap cone and
## range. Aim assist off (or strength 0) means no snap; when on, the snap is always full.
func _acquire_throw_target(requested: Vector3) -> Node3D:
	if _assist_strength() <= 0.0 or not is_inside_tree() or tool_definition == null:
		return null
	var candidates: Array[Node3D] = _lock_candidates()
	var positions: Array[Vector3] = []
	for node: Node3D in candidates:
		positions.append(node.global_position)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var index: int = TaijutsuSelector.throw_snap_target(global_position, requested, positions,
		tool_definition.throw_snap_cone_degrees, tool_definition.throw_snap_reach(),
		func(i: int) -> bool: return _line_clear(space, candidates[i]))
	return candidates[index] if index >= 0 else null


## T-120: at release, re-point the committed throw at the snapped enemy's current position, so
## a target that moved during startup is still hit. Drops the snap if it became unlockable.
func _refresh_throw_aim() -> void:
	if _throw_target == null:
		return
	if not is_instance_valid(_throw_target) or not is_lockable(_throw_target):
		_throw_target = null
		return
	var to_throw: Vector3 = _throw_target.global_position - global_position
	to_throw.y = 0.0
	if to_throw.is_zero_approx():
		return
	_strike_aim = to_throw.normalized()
	facing = _strike_aim
	if visual != null:
		visual.rotation.y = atan2(_strike_aim.x, _strike_aim.z)


## T-110: enemies a strike may lock: alive, collidable on the enemy layer, not being freed, and
## not opted out through an `is_targetable() -> bool` method.
func _lock_candidates() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if is_lockable(node):
			out.append(node as Node3D)
	return out


static func is_lockable(node: Node) -> bool:
	if not (node is Node3D) or not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
		return false
	if not node.has_method("take_hit"):
		return false
	if node is CollisionObject3D and ((node as CollisionObject3D).collision_layer & MeleeHitbox.ENEMIES_LAYER_MASK) == 0:
		return false
	if node is Grunt and (node as Grunt).state == Grunt.State.DEAD:
		return false
	if node.has_method("is_targetable") and not bool(node.call("is_targetable")):
		return false
	return true


## T-110: true when no world geometry stands between this player and `target` at chest height.
func _line_clear(space: PhysicsDirectSpaceState3D, target: Node3D) -> bool:
	if space == null or target == null:
		return false
	var from: Vector3 = global_position + Vector3.UP * pressure_sight_height
	var to: Vector3 = target.global_position
	to.y = from.y
	if from.distance_squared_to(to) < 0.0001:
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to, JutsuShape.LAYER_WORLD, [get_rid()])
	query.collide_with_areas = false
	return space.intersect_ray(query).is_empty()


## T-110: the strike's reach along `dir`, cut short where a wall stands in the way. Hit volume
## and air-force effect both use it, so neither passes through walls.
func _clear_reach(dir: Vector3, reach: float) -> float:
	if not is_inside_tree() or reach <= 0.0:
		return reach
	var from: Vector3 = global_position + Vector3.UP * pressure_sight_height
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * reach, JutsuShape.LAYER_WORLD, [get_rid()])
	query.collide_with_areas = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return reach
	var wall: Vector3 = hit["position"]
	return clampf(Vector2(wall.x - from.x, wall.z - from.z).length(), 0.0, reach)


## T-110: where a pressure hit lands. A limb already on the body keeps its contact; air that
## carried the hit lands on the near side of the enemy's body, at the limb's height.
func _pressure_contact_point(limb: Vector3, target: Node3D) -> Vector3:
	var body: Vector3 = target.global_position
	body.y = clampf(limb.y, target.global_position.y + 0.5, target.global_position.y + 1.5)
	if Vector2(limb.x - body.x, limb.z - body.z).length() <= pressure_limb_contact:
		return limb
	return body - _strike_aim * 0.3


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


func _update_blade_trails(delta: float) -> void:
	if tool_definition == null or tool_definition.blade_trail_pieces.is_empty():
		return
	var mount: ToolMount = get_node_or_null(^"ToolMount") as ToolMount
	if mount == null:
		return
	while _blade_trails.size() < tool_definition.blade_trail_pieces.size():
		var trail := BladeSlashTrail.new()
		trail.feedback_profile = feedback_profile
		trail.lifetime = tool_definition.blade_trail_lifetime
		trail.width = tool_definition.blade_trail_width
		add_child(trail)
		_blade_trails.append(trail)
	var tool_move: bool = taijutsu.current_move == tool_definition.link_move or tool_definition.link_combo.has(taijutsu.current_move) or _is_twin_spin()
	for index: int in _blade_trails.size():
		var piece: StringName = tool_definition.blade_trail_pieces[index]
		var tip: Node3D = mount.socket(piece, &"Tip")
		var grip: Node3D = mount.socket(piece, &"Grip")
		# The authored slash snaps into contact during late startup. Trace that motion too;
		# waiting for active frames would only draw the follow-through after the cut.
		var emitting: bool = state == State.ATTACK and taijutsu.phase in [TaijutsuRouter.Phase.STARTUP, TaijutsuRouter.Phase.ACTIVE] and tool_move and mount.is_drawn(piece) and tip != null and grip != null
		_blade_trails[index].sample(tip.global_position if tip != null else Vector3.ZERO, grip.global_position if grip != null else Vector3.ZERO, delta, emitting)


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
	if air_force_vfx != null:
		air_force_vfx.stop()
	if state == State.ATTACK:
		_set_state(State.MOVE)
	style_changed.emit(style)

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
		weave_input.set_input_locked(menu_blocks_input() or state in [State.JUMP, State.DASH, State.HIT_STUN, State.DEAD, State.CHANNEL, State.RUSH] or (_is_twin_spin() and taijutsu.phase != TaijutsuRouter.Phase.RECOVERY))


## T-078: skid to a stop along `direction`, covering `distance` over `duration` with speed falling
## linearly to zero. Plays the skid-stop clip and tells the VFX (skid puff). Stick input, attack,
## weave, dash or hit ends it at once, so control never waits.
func start_skid(direction: Vector3, distance: float, duration: float, from_dash: bool) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx() or duration <= 0.0:
		return
	run_motion.start_slide(flat, distance, duration)
	facing = run_motion.slide_direction
	# Carry straight into the skid so it doesn't stall for a frame at zero.
	velocity.x = run_motion.slide_direction.x * run_motion.slide_peak
	velocity.z = run_motion.slide_direction.z * run_motion.slide_peak
	if animator != null:
		animator.play_skid_stop()
	skid_started.emit(from_dash)


## A run released at speed skids to a stop instead of halting dead. Tracks the run while the stick
## is pushed, then fires as soon as the stick falls below the release tilt, using the remembered
## run (an analog stick decelerates the body on its way back to centre).
func _check_run_skid(delta: float) -> void:
	var ran: bool = run_motion.should_skid(heading, velocity, delta, run_release_threshold,
		run_skid_min_speed, run_skid_min_time, run_release_grace)
	if run_skid_enabled and ran:
		start_skid(run_motion.run_direction, run_slide_distance, run_slide_duration, false)


func _slide_velocity(delta: float) -> Vector3:
	return run_motion.slide_velocity(heading, delta, skid_cancel_threshold)


func is_sliding() -> bool:
	return run_motion.is_sliding()


## Pressing off from a standstill launches the run (pose + smoke); never delays movement.
func _check_run_launch() -> void:
	var starting: bool = run_motion.should_launch(heading, velocity, run_release_threshold, run_launch_max_speed)
	if not starting or not run_launch_enabled:
		return
	if animator != null:
		animator.play_run_launch()
	run_launched.emit()


func set_ninja_tool(tool_id: StringName) -> void:
	if String(tool_id) not in ["kunai", "shuriken", "sword", "giant_shuriken"]:
		return
	if ninja_tool == String(tool_id) and tool_definition != null:
		return
	# Picker changes retire old pickup tokens and cancel any pending tool action.
	_clear_tool_projectiles()
	_tool_combo_position = 0
	for trail: BladeSlashTrail in _blade_trails:
		trail.queue_free()
	_blade_trails.clear()
	taijutsu.cancel_all(true)
	if state == State.ATTACK:
		_set_state(State.MOVE)
	ninja_tool = String(tool_id)
	tool_definition = NinjaToolDef.find(tool_id)
	tool_ammo.configure(tool_definition.ammo_count if tool_definition != null else 0,
		tool_definition.recharge_time if tool_definition != null else 0.0)
	tool_changed.emit(tool_id)


func menu_blocks_input() -> bool:
	if not is_inside_tree():
		return false
	for panel: Node in get_tree().get_nodes_in_group(&"gameplay_input_blockers"):
		if panel.has_method("blocks_gameplay_input") and panel.blocks_gameplay_input():
			return true
	return false


## Camera yaw is sampled by movement and move-start aiming through the same entry point.
func movement_camera_yaw() -> float:
	if is_inside_tree():
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera is ThirdPersonCamera:
			var follow_camera := camera as ThirdPersonCamera
			if follow_camera.is_third_person_active() and follow_camera.follow_target == self:
				return follow_camera.orbit_yaw
	return control_yaw


func start_jump() -> bool:
	if state != State.MOVE or _jump_active or not is_on_floor() or menu_blocks_input():
		return false
	if jump_profile == null or jump_profile.air_duration <= 0.0 or jump_profile.apex_height <= 0.0:
		return false
	_jump_peak = minf(jump_profile.apex_height, _jump_ceiling_clearance())
	if _jump_peak <= jump_profile.ceiling_margin:
		return false
	_jump_elapsed = 0.0
	_jump_height = 0.0
	_jump_has_landed = false
	_jump_active = true
	clear_impact_slowdown()
	_set_state(State.JUMP)
	jump_started.emit()
	return true

func get_jump_height() -> float:
	return _jump_height

func _jump_ceiling_clearance() -> float:
	var collision: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or collision.shape == null or not is_inside_tree():
		return jump_profile.apex_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.motion = Vector3.UP * jump_profile.apex_height
	query.collision_mask = JutsuShape.LAYER_WORLD
	query.exclude = [get_rid()]
	# Shape casts ignore initial overlaps. Treat contact above the capsule center as a ceiling.
	var contacts: PackedVector3Array = get_world_3d().direct_space_state.collide_shape(query)
	for index: int in range(0, contacts.size(), 2):
		if contacts[index].y > query.transform.origin.y:
			return 0.0
	var result: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	return maxf(0.0, jump_profile.apex_height * result[0] - jump_profile.ceiling_margin)

func _advance_jump(delta: float) -> void:
	if not _jump_active:
		return
	_jump_elapsed += delta
	var air: float = (_jump_elapsed - jump_profile.takeoff_duration) / jump_profile.air_duration
	_jump_height = 4.0 * _jump_peak * air * (1.0 - air) if air > 0.0 and air < 1.0 else 0.0
	_jump_height = minf(_jump_height, _jump_ceiling_clearance())
	if air >= 1.0 and not _jump_has_landed:
		_jump_has_landed = true
		jump_landed.emit()
	if _jump_elapsed >= jump_profile.takeoff_duration + jump_profile.air_duration + jump_profile.landing_duration:
		_reset_jump()
		if state == State.JUMP:
			_set_state(State.MOVE)
			if animator != null:
				animator.play_locomotion(not heading.is_zero_approx())

func _reset_jump() -> void:
	_jump_active = false
	_jump_height = 0.0
	_jump_elapsed = 0.0
	if visual != null:
		visual.position.y = 0.0
