extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")

var world: Node3D
var player: PlayerController


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	world.add_child(player)


func test_all_15_t018_animation_clips_exist_on_player_model() -> void:
	var expected: Array[StringName] = [
		&"idle", &"run", &"dash",
		&"light_1", &"light_2", &"light_3", &"launcher", &"guard_break", &"charged_heavy", &"dash_strike",
		&"weave", &"twin_weave", &"cast_release", &"hit", &"death",
	]
	for clip: StringName in expected:
		assert_true(player.animator.has_clip(clip), "Missing animation clip: %s" % clip)


func test_basic_attack_transitions_state_and_plays_animation() -> void:
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_true(player.trigger_light_attack())
	assert_eq(player.state, PlayerController.State.ATTACK)
	assert_eq(player.animator.current_animation_name(), player.taijutsu.current_move.animation)
	var first_clip: StringName = player.animator.current_animation_name()

	# Chain into light_2 within cancel window.
	player.taijutsu.advance(player.taijutsu.current_move.startup + player.taijutsu.current_move.active + player.taijutsu.current_move.transition_time + 0.001)
	assert_true(player.trigger_light_attack())
	assert_eq(player.animator.current_animation_name(), player.taijutsu.current_move.animation)
	assert_ne(player.animator.current_animation_name(), first_clip)

	# Dash cancels recovery back to DASH state and plays dash animation.
	player.taijutsu.advance(player.taijutsu.current_move.startup + player.taijutsu.current_move.active + player.taijutsu.current_move.transition_time + 0.001)
	assert_true(player.start_dash())
	assert_eq(player.state, PlayerController.State.DASH)
	assert_eq(player.animator.current_animation_name(), &"dash")


func test_weave_pauses_chakra_updates_overhead_display_and_casts_bullet() -> void:
	player.chakra_bar.spend(30.0) # current = 70
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	assert_eq(player.state, PlayerController.State.WEAVE)
	assert_true(player.chakra_bar.weaving)
	assert_eq(player.animator.current_animation_name(), &"weave")
	assert_true(player.overhead_weave.visible)

	# Chakra recharge is paused while weaving.
	player.chakra_bar.advance(1.0)
	assert_almost_eq(player.chakra_bar.current, 70.0, 0.001)

	# Flick UP -> RIGHT (Bullet recipe) and confirm overhead glyphs appear.
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.RIGHT)
	assert_eq(player.overhead_weave.glyph_count(), 2)

	var result := WeaveResult.new()
	result.mode = WeaveResult.Mode.SINGLE
	result.right = [Sign.UP, Sign.RIGHT]
	var cast_count: Array[int] = [0]
	player.jutsu_cast_succeeded.connect(func(_j: JutsuDef, _c: JutsuCast) -> void: cast_count[0] += 1)

	var outcome: JutsuMatcher.Result = player.resolve_weave_result(result)
	assert_true(outcome.is_match())
	assert_eq(cast_count[0], 0)
	assert_not_null(player.prepared_jutsu)
	assert_true(player.cast_prepared_jutsu())
	assert_eq(cast_count[0], 1)
	assert_false(player.chakra_bar.weaving)
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_eq(player.animator.current_animation_name(), &"cast_release")
	assert_lt(player.chakra_bar.current, 70.0)


func test_wrong_weave_fizzles_and_charges_fizzle_cost() -> void:
	var before: float = player.chakra_bar.current
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.LEFT)
	var result := WeaveResult.new()
	result.mode = WeaveResult.Mode.SINGLE
	result.right = [Sign.LEFT]
	var fizzled: Array[StringName] = []
	player.jutsu_fizzled.connect(func(_w: WeaveResult, reason: StringName) -> void: fizzled.append(reason))

	var outcome: JutsuMatcher.Result = player.resolve_weave_result(result)
	assert_true(outcome.is_fizzle())
	assert_eq(fizzled, [&"wrong_recipe"])
	assert_almost_eq(player.chakra_bar.current, before - player.chakra_bar.fizzle_cost, 0.001)

func test_aim_change_during_startup_does_not_rotate_strike_or_slash() -> void:
	player.aim = Vector3.RIGHT
	player.trigger_light_attack()
	player.aim = Vector3.FORWARD
	player.taijutsu.advance(player.taijutsu.current_move.startup + 0.001)
	assert_eq(player._strike_aim, Vector3.RIGHT)
	assert_true((-player._slash_mesh.global_basis.z.normalized()).is_equal_approx(Vector3.RIGHT))
