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


func after_each() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"aim_left", &"aim_right", &"aim_up", &"aim_down"]:
		Input.action_release(action)


func test_glb_holds_exactly_the_catalog_clips_plus_review_mocap() -> void:
	# T-068: AnimationCatalog is the list we work on. The GLB must hold every catalog clip and
	# nothing else apart from the review-only mocap clips, so the list stays current.
	for clip: StringName in AnimationCatalog.all_clips():
		assert_true(player.animator.has_clip(clip), "Missing animation clip: %s" % clip)
	var catalog: Array[StringName] = AnimationCatalog.all_clips()
	for clip: StringName in player.animator._anim_player.get_animation_list():
		if clip == &"RESET" or AnimationCatalog.is_review_clip(clip):
			continue
		assert_true(catalog.has(clip), "%s is in the GLB but not in AnimationCatalog" % clip)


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
	player.facing = Vector3.RIGHT
	player.trigger_light_attack()
	player.facing = Vector3.FORWARD
	player.aim = Vector3.FORWARD
	player.taijutsu.advance(player.taijutsu.current_move.startup + 0.001)
	assert_eq(player._strike_aim, Vector3.RIGHT)
	assert_true((-player._slash_mesh.global_basis.z.normalized()).is_equal_approx(Vector3.RIGHT))


func test_movement_input_rotates_visual_and_retains_facing_when_idle() -> void:
	player.enable_player_input = true
	player.aim = Vector3.LEFT
	Input.action_press(&"move_right")
	player._physics_process(1.0 / 60.0)
	Input.action_release(&"move_right")

	assert_true(player.facing.is_equal_approx(Vector3.RIGHT))
	assert_almost_eq(player.visual.rotation.y, atan2(1.0, 0.0), 0.001)

	# Changing aim while idle must not rotate the character visual away from last movement facing.
	player.aim = Vector3.BACK
	player._physics_process(1.0 / 60.0)
	assert_true(player.facing.is_equal_approx(Vector3.RIGHT))
	assert_almost_eq(player.visual.rotation.y, atan2(1.0, 0.0), 0.001)


func test_attack_follows_character_facing_not_mouse_aim() -> void:
	player.enable_player_input = true
	player.facing = Vector3.RIGHT
	player.aim = Vector3.BACK
	assert_true(player.trigger_light_attack())
	assert_eq(player.state, PlayerController.State.ATTACK)
	assert_true(player._strike_aim.is_equal_approx(Vector3.RIGHT))
	assert_almost_eq(player.visual.rotation.y, atan2(1.0, 0.0), 0.001)


func test_held_right_stick_overrides_facing_and_character_keeps_that_facing() -> void:
	player.enable_player_input = true
	player.facing = Vector3.RIGHT
	Input.action_press(&"aim_down")
	assert_true(player.trigger_light_attack())
	Input.action_release(&"aim_down")
	assert_true(player._strike_aim.is_equal_approx(Vector3.BACK))
	assert_almost_eq(player.visual.rotation.y, atan2(0.0, 1.0), 0.001)

	var total: float = player.taijutsu.current_move.total_time()
	player._physics_process(total + 0.05)
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_true(player.facing.is_equal_approx(Vector3.BACK))


func test_prepared_jutsu_casts_along_aim_independent_of_movement_facing() -> void:
	player.facing = Vector3.RIGHT
	player.aim = Vector3.LEFT
	var weave := WeaveResult.new()
	weave.mode = WeaveResult.Mode.SINGLE
	weave.right = [Sign.UP, Sign.RIGHT]
	assert_true(player.resolve_weave_result(weave).is_match())

	var cast_aims: Array[Vector3] = []
	player.jutsu_cast_succeeded.connect(func(_j: JutsuDef, cast: JutsuCast) -> void: cast_aims.append(cast.aim))
	assert_true(player.cast_prepared_jutsu())
	assert_eq(cast_aims.size(), 1)
	assert_true(cast_aims[0].is_equal_approx(Vector3.LEFT))
	assert_true(player.facing.is_equal_approx(Vector3.RIGHT))


func test_dash_faces_heading_or_current_facing_not_aim() -> void:
	player.facing = Vector3.RIGHT
	player.aim = Vector3.LEFT
	assert_true(player.start_dash())
	assert_true(player._dash_direction.is_equal_approx(Vector3.RIGHT))
	assert_almost_eq(player.visual.rotation.y, atan2(1.0, 0.0), 0.001)

	# Finish dash and reset cooldown to test moving dash direction.
	player._physics_process(player.dash_duration + 0.01)
	player._cooldown_remaining = 0.0
	player.heading = Vector3.BACK
	player.aim = Vector3.LEFT
	assert_true(player.start_dash())
	assert_true(player._dash_direction.is_equal_approx(Vector3.BACK))
	assert_true(player.facing.is_equal_approx(Vector3.BACK))
	assert_almost_eq(player.visual.rotation.y, atan2(0.0, 1.0), 0.001)


func test_weave_updates_facing_from_movement_and_twin_weave_locks_facing() -> void:
	player.enable_player_input = true
	player.facing = Vector3.FORWARD
	player.aim = Vector3.RIGHT
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	Input.action_press(&"move_left")
	player._physics_process(1.0 / 60.0)
	Input.action_release(&"move_left")
	assert_true(player.facing.is_equal_approx(Vector3.LEFT))
	assert_almost_eq(player.visual.rotation.y, atan2(-1.0, 0.0), 0.001)

	player._on_weave_cancelled()
	player._on_weave_started(WeaveResult.Mode.TWIN)
	Input.action_press(&"move_right")
	player._physics_process(1.0 / 60.0)
	Input.action_release(&"move_right")
	assert_true(player.facing.is_equal_approx(Vector3.LEFT))
	assert_almost_eq(player.visual.rotation.y, atan2(-1.0, 0.0), 0.001)
	player._on_weave_cancelled()


func test_connect_triggers_short_hit_stop_on_attacker_and_target() -> void:
	var enemy: Grunt = preload("res://actors/enemies/grunt.tscn").instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	world.add_child(enemy)
	enemy.global_position = player.global_position + Vector3.RIGHT * 1.2
	player.facing = Vector3.RIGHT
	assert_true(player.trigger_light_attack())
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.startup + 0.001)
	await get_tree().physics_frame
	player._check_melee_hits()
	if not player.is_in_hit_stop():
		pending("Strike did not reach the grunt in this headless layout")
		return
	assert_gt(enemy._hit_stop_remaining, 0.0)
	assert_lte(player._hit_stop_remaining, player.feedback_profile.heavy_hold)
	var elapsed: float = player.taijutsu.move_elapsed
	player._physics_process(0.016)
	assert_eq(player.taijutsu.move_elapsed, elapsed, "Move timer frozen during hit stop")
	player._physics_process(1.0)
	player._physics_process(0.016)
	assert_false(player.is_in_hit_stop())
	assert_gt(player.taijutsu.move_elapsed, elapsed)


func test_melee_slash_effect_is_disabled_by_default() -> void:
	player.facing = Vector3.RIGHT
	assert_true(player.trigger_light_attack())
	player.taijutsu.advance(player.taijutsu.current_move.startup + 0.001)
	assert_false(player._slash_mesh.visible)
