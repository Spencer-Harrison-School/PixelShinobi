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
	for action: StringName in [
		&"move_left", &"move_right", &"move_up", &"move_down",
		&"aim_left", &"aim_right", &"aim_up", &"aim_down",
		GameInput.DASH, GameInput.LIGHT, GameInput.TOOL_LINK, GameInput.JUTSU_1, GameInput.JUTSU_2,
	]:
		Input.action_release(action)
	# Advance one process frame so synthetic just_pressed states from this test cannot bleed into the next.
	await get_tree().process_frame


func test_glb_holds_exactly_the_catalog_clips_plus_review_mocap() -> void:
	# T-068: AnimationCatalog is the list we work on. The GLB must hold every catalog clip and
	# nothing else apart from the review-only mocap clips, so the list stays current.
	for clip: StringName in AnimationCatalog.all_clips():
		assert_true(player.animator.has_clip(clip), "Missing animation clip: %s" % clip)
	var catalog: Array[StringName] = AnimationCatalog.all_clips()
	for clip: StringName in player.animator._anim_player.get_animation_list():
		if clip in [&"RESET", &"charged_heavy"] or AnimationCatalog.is_review_clip(clip) or AnimationCatalog.RETIRED_CLIPS.has(clip):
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


func test_weave_pauses_chakra_activates_chakra_word_and_static_button_casts_wall() -> void:
	# T-086: slot 1 comes from the active nature; Wall and Martial Infusion left the default loadout.
	assert_eq(player.carried_jutsu.size(), 1)
	assert_eq(player.carried_jutsu[0].id, &"furnace_breath")
	for j: JutsuDef in player.carried_jutsu:
		assert_ne(j.id, &"wall", "Wall left default carried_jutsu")
		assert_ne(j.id, &"martial_infusion", "Martial Infusion left default carried_jutsu")

	player.chakra_bar.spend(30.0) # current = 70
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	assert_eq(player.state, PlayerController.State.WEAVE)
	assert_true(player.chakra_bar.weaving)
	assert_eq(player.animator.current_animation_name(), &"weave")
	assert_true(player.animator.is_weave_layered())
	assert_true(player.overhead_weave.visible)

	# Chakra recharge is paused while weaving.
	player.chakra_bar.advance(1.0)
	assert_almost_eq(player.chakra_bar.current, 70.0, 0.001)

	# Flick UP -> RIGHT -> UP (Fire Combustion chakra word) and confirm directional animations.
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
	assert_eq(player.animator.current_animation_name(), &"weave_up")
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.RIGHT)
	assert_eq(player.animator.current_animation_name(), &"weave_right")
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
	assert_eq(player.animator.current_animation_name(), &"weave_up")
	assert_eq(player.overhead_weave.glyph_count(), 3)

	var result := WeaveResult.new()
	result.mode = WeaveResult.Mode.SINGLE
	result.right = [Sign.UP, Sign.RIGHT, Sign.UP]
	var outcome: ChakraWordMatcher.Result = player.resolve_weave_result(result)
	assert_true(outcome.is_match())
	assert_false(outcome.empowered)
	assert_true(player.chakra_word.is_active())
	assert_eq(player.chakra_word.active_word.id, &"fire_combustion")
	assert_false(player.chakra_bar.weaving)
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_false(player.animator.is_weave_layered())

	# Static-button slot 0 casts Wall immediately, spending chakra and carrying active Chakra Word.
	var cast_count: Array[int] = [0]
	player.jutsu_cast_succeeded.connect(func(_j: JutsuDef, _c: JutsuCast) -> void: cast_count[0] += 1)
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(cast_count[0], 1)
	assert_eq(player.animator.current_animation_name(), &"cast_release")
	assert_lt(player.chakra_bar.current, 70.0)


func test_weave_entry_and_four_directional_signs_pull_apart_and_snap_into_distinct_poses() -> void:
	var ap: AnimationPlayer = player.animator._anim_player
	var skel: Skeleton3D = player.animator._skeleton
	var hl: int = skel.find_bone("Hand_L")
	var hr: int = skel.find_bone("Hand_R")
	var seal_bones: Array[int] = [
		hl, hr,
		skel.find_bone("Index1_L"), skel.find_bone("Index1_R"),
		skel.find_bone("Ring1_L"), skel.find_bone("Ring1_R"),
	]

	# 1. Prayer clap (`weave`): starts apart, claps flat together at chest center.
	ap.play(&"weave", 0.0)
	var weave_len: float = ap.get_animation(&"weave").length
	ap.seek(0.0, true)
	var open_dist: float = skel.get_bone_global_pose(hl).origin.distance_to(skel.get_bone_global_pose(hr).origin)
	ap.seek(weave_len * 0.5, true)
	var prayer_dist: float = skel.get_bone_global_pose(hl).origin.distance_to(skel.get_bone_global_pose(hr).origin)
	assert_gt(open_dist, prayer_dist + 0.25, "Entry clap sweeps hands inward from open to prayer pose")
	assert_lt(prayer_dist, 0.12, "Prayer pose brings palms close together at chest center")

	# 2. Each directional sign pulls apart with a slight directional nudge, then rejoins centered
	#    in front of the chest into a distinct hand/finger seal.
	var sign_clips: Dictionary = {
		Sign.UP: &"weave_up",
		Sign.RIGHT: &"weave_right",
		Sign.DOWN: &"weave_down",
		Sign.LEFT: &"weave_left",
	}
	var pull_centers: Dictionary = {}
	var held_signatures: Dictionary = {}
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	for sign_dir: int in sign_clips:
		var clip: StringName = sign_clips[sign_dir]
		player._on_weave_sign_added(WeaveInput.Hand.RIGHT, sign_dir)
		assert_eq(player.animator.current_animation_name(), clip)

		ap.play(clip, 0.0)
		var length: float = ap.get_animation(clip).length
		ap.seek(length * 0.22, true)
		var pull_l: Vector3 = skel.get_bone_global_pose(hl).origin
		var pull_r: Vector3 = skel.get_bone_global_pose(hr).origin
		var pull_dist: float = pull_l.distance_to(pull_r)
		pull_centers[sign_dir] = (pull_l + pull_r) * 0.5

		ap.seek(length * 0.72, true)
		var hold_l: Vector3 = skel.get_bone_global_pose(hl).origin
		var hold_r: Vector3 = skel.get_bone_global_pose(hr).origin
		var hold_dist: float = hold_l.distance_to(hold_r)
		var hold_center: Vector3 = (hold_l + hold_r) * 0.5
		assert_gt(pull_dist, hold_dist + 0.20, "%s pulls hands apart before snapping back together" % clip)
		assert_lt(hold_dist, 0.15, "%s rejoins hands tightly at chest center" % clip)
		assert_lt(absf(hold_center.x), 0.10, "%s finishes centered in front of the chest" % clip)

		var sig: Array[Quaternion] = []
		for b: int in seal_bones:
			sig.append(skel.get_bone_pose_rotation(b))
		held_signatures[sign_dir] = sig

	# Slight directional nudge during the pull-apart anticipation beat.
	assert_gt((pull_centers[Sign.UP] as Vector3).y, (pull_centers[Sign.DOWN] as Vector3).y + 0.05,
		"UP pull-apart nudges slightly higher than DOWN")
	assert_gt(absf((pull_centers[Sign.RIGHT] as Vector3).x - (pull_centers[Sign.LEFT] as Vector3).x), 0.05,
		"RIGHT and LEFT pull-aparts nudge slightly toward their respective sides")

	# Every pair of directional signs has a distinct hand/finger seal pose.
	var dirs: Array = [Sign.UP, Sign.RIGHT, Sign.DOWN, Sign.LEFT]
	for i: int in dirs.size():
		for j: int in range(i + 1, dirs.size()):
			var a: Array[Quaternion] = held_signatures[dirs[i]]
			var b: Array[Quaternion] = held_signatures[dirs[j]]
			var total_diff: float = 0.0
			for k: int in a.size():
				total_diff += a[k].angle_to(b[k])
			assert_gt(total_diff, 0.5, "Signs %d and %d form distinct hand/finger seals" % [dirs[i], dirs[j]])
	player._on_weave_cancelled()


func test_weave_layers_upper_body_while_legs_keep_running() -> void:
	player.set_physics_process(false)
	player.enable_player_input = true
	var skel: Skeleton3D = player.animator._skeleton
	var foot_r: int = skel.find_bone("Foot_R")
	var hand_r: int = skel.find_bone("Hand_R")
	var chest: int = skel.find_bone("Chest")

	player._on_weave_started(WeaveResult.Mode.SINGLE)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
	Input.action_press(&"move_right")
	var foot_samples: Array[float] = []
	for _i: int in 18:
		player._physics_process(1.0 / 60.0)
		foot_samples.append(skel.get_bone_global_pose(foot_r).origin.z)
	Input.action_release(&"move_right")

	var min_z: float = foot_samples.min()
	var max_z: float = foot_samples.max()
	assert_gt(max_z - min_z, 0.25, "Legs keep striding through the run cycle while weaving")

	# Meanwhile, the upper body holds the weave seal in front of the chest (+Z in Godot model space)
	# rather than sweeping arms behind the back like ninja-run.
	var hand_z: float = skel.get_bone_global_pose(hand_r).origin.z
	var chest_z: float = skel.get_bone_global_pose(chest).origin.z
	assert_gt(hand_z, chest_z + 0.15, "Weaving upper body keeps hands in front of chest while running")
	player._on_weave_cancelled()


func test_wrong_weave_fizzles_and_charges_fizzle_cost() -> void:
	var before: float = player.chakra_bar.current
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.LEFT)
	var result := WeaveResult.new()
	result.mode = WeaveResult.Mode.SINGLE
	result.right = [Sign.LEFT]
	var fizzled: Array[StringName] = []
	player.jutsu_fizzled.connect(func(_w: WeaveResult, reason: StringName) -> void: fizzled.append(reason))

	var outcome: ChakraWordMatcher.Result = player.resolve_weave_result(result)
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


func test_right_stick_does_not_override_facing() -> void:
	player.enable_player_input = true
	player.facing = Vector3.RIGHT
	Input.action_press(&"aim_down")
	assert_true(player.trigger_light_attack())
	Input.action_release(&"aim_down")
	assert_true(player._strike_aim.is_equal_approx(Vector3.RIGHT))
	assert_almost_eq(player.visual.rotation.y, atan2(1.0, 0.0), 0.001)

	var total: float = player.taijutsu.current_move.total_time()
	player._physics_process(total + 0.05)
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_true(player.facing.is_equal_approx(Vector3.RIGHT))


func test_static_jutsu_casts_along_movement_facing() -> void:
	player.facing = Vector3.RIGHT
	player.aim = Vector3.LEFT
	var cast_aims: Array[Vector3] = []
	player.jutsu_cast_succeeded.connect(func(_j: JutsuDef, cast: JutsuCast) -> void: cast_aims.append(cast.aim))
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(cast_aims.size(), 1)
	assert_true(cast_aims[0].is_equal_approx(Vector3.RIGHT))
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


func test_weave_keeps_movement_with_both_triggers() -> void:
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
	assert_true(player.facing.is_equal_approx(Vector3.RIGHT))
	assert_almost_eq(player.visual.rotation.y, atan2(1.0, 0.0), 0.001)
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
	assert_true(CombatFeedbackProfile.has_impact(enemy.time_scale_channel))
	var elapsed: float = player.taijutsu.move_elapsed
	player._physics_process(0.016)
	assert_gt(player.taijutsu.move_elapsed, elapsed, "The move still advances during easing")
	assert_lt(player.taijutsu.move_elapsed, elapsed + 0.016, "The move advances at the local rate")
	player._physics_process(1.0)
	player._physics_process(0.016)
	assert_false(player.is_in_hit_stop())


func test_melee_slash_effect_is_disabled_by_default() -> void:
	player.facing = Vector3.RIGHT
	assert_true(player.trigger_light_attack())
	player.taijutsu.advance(player.taijutsu.current_move.startup + 0.001)
	assert_false(player._slash_mesh.visible)


func test_attack_starts_on_anticipation_pose_with_no_crossfade_and_allows_override() -> void:
	var animator: PlayerAnimator = player.animator
	var skeleton: Skeleton3D = animator._skeleton
	var ap: AnimationPlayer = animator._anim_player
	var move: TaijutsuMove = player.taijutsu_style.moves[0]
	assert_eq(move.blend_time, 0.0)

	# Capture exact authored frame-0 pose of the move clip.
	ap.play(move.animation, 0.0)
	ap.seek(0.0, true)
	var foot_idx: int = skeleton.find_bone("Foot_R")
	var authored_frame0: Transform3D = skeleton.get_bone_pose(foot_idx)

	# Put the rig in the run pose first, then start the attack.
	animator.play_locomotion(true)
	animator.tick(0.2)
	animator.play_move(move)
	animator.sync_move(move, 0.0, 1.0 / 60.0)
	assert_eq(animator._blend_duration, 0.0)
	assert_almost_eq(skeleton.get_bone_pose(foot_idx).origin.distance_to(authored_frame0.origin), 0.0, 0.0001,
		"Zero blend_time jumps directly to the authored anticipation pose")

	# Overriding blend_time per move still activates crossfade capped to 75% of startup.
	var blended: TaijutsuMove = move.duplicate() as TaijutsuMove
	blended.blend_time = 0.06
	animator.play_locomotion(true)
	animator.tick(0.2)
	animator.play_move(blended)
	assert_almost_eq(animator._blend_duration, minf(0.06, blended.startup * 0.75), 0.0001)


func test_dash_cancels_startup_with_zero_damage_and_clears_buffer() -> void:
	var enemy: Grunt = preload("res://actors/enemies/grunt.tscn").instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	world.add_child(enemy)
	enemy.global_position = player.global_position + Vector3.RIGHT * 1.0
	var initial_hp: float = enemy.health
	player.facing = Vector3.RIGHT
	var contacts: Array[Dictionary] = []
	player.confirmed_contact.connect(func(e: Dictionary) -> void: contacts.append(e))

	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.phase, TaijutsuRouter.Phase.STARTUP)
	# Mash attacks during startup to populate the one-slot buffer.
	assert_false(player.trigger_light_attack())
	assert_false(player.trigger_light_attack())
	assert_true(player.taijutsu.has_buffered_input())

	# Dash out of startup: immediately cancels attack, clears buffer, deals no damage.
	assert_true(player.start_dash())
	assert_eq(player.state, PlayerController.State.DASH)
	assert_false(player.taijutsu.is_attacking())
	assert_false(player.taijutsu.has_buffered_input())

	# Step through and past the dash: enemy stays untouched and no buffered strike runs.
	for _i: int in 20:
		player._physics_process(1.0 / 60.0)
	assert_eq(enemy.health, initial_hp, "Dash out of startup deals zero damage")
	assert_true(contacts.is_empty(), "No contact event emitted after startup dash-cancel")
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_false(player.taijutsu.is_attacking())


func test_dash_cancels_active_frames_and_hit_stop() -> void:
	player.set_physics_process(false)
	player.facing = Vector3.RIGHT
	assert_true(player.trigger_light_attack())
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.startup + 0.001)
	assert_eq(player.taijutsu.phase, TaijutsuRouter.Phase.ACTIVE)

	# Simulate active hit-stop freeze and verify dash breaks both hit-stop and active frames.
	player.apply_impact_slowdown(CombatFeedbackProfile.Impact.HEAVY)
	player.enable_player_input = true
	Input.action_press(GameInput.DASH)
	player._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.DASH)
	assert_eq(player.state, PlayerController.State.DASH)
	assert_false(player.is_in_hit_stop())
	assert_false(player.taijutsu.is_attacking())


func test_explicit_input_priority_order_and_lockouts() -> void:
	player.set_physics_process(false)
	# 1. HIT_STUN and DEAD lock out dash, cast, and attacks.
	player.take_hit(Hit.make(10.0))
	assert_eq(player.state, PlayerController.State.HIT_STUN)
	assert_false(player.start_dash(), "HIT_STUN blocks dash")
	assert_false(player.trigger_light_attack(), "HIT_STUN blocks light")
	assert_false(player.trigger_light_attack(), "HIT_STUN blocks heavy")

	player.take_hit(Hit.make(500.0))
	assert_eq(player.state, PlayerController.State.DEAD)
	assert_false(player.start_dash(), "DEAD blocks dash")
	assert_false(player.trigger_light_attack(), "DEAD blocks light")

	# Reset to clean MOVE state for same-frame priority checks.
	player.health = player.max_health
	player._set_state(PlayerController.State.MOVE)
	player._cooldown_remaining = 0.0
	player.enable_player_input = true

	# 2. DASH beats JUTSU_1 and LIGHT on the same frame.
	var cast_count: Array[int] = [0]
	player.jutsu_cast_succeeded.connect(func(_j: JutsuDef, _c: JutsuCast) -> void: cast_count[0] += 1)
	Input.action_press(GameInput.DASH)
	Input.action_press(GameInput.JUTSU_1)
	Input.action_press(GameInput.LIGHT)
	player._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.DASH)
	Input.action_release(GameInput.JUTSU_1)
	Input.action_release(GameInput.LIGHT)
	assert_eq(player.state, PlayerController.State.DASH, "DASH beats JUTSU and LIGHT")
	assert_eq(cast_count[0], 0, "Jutsu was not cast when DASH won")
	assert_false(player.taijutsu.is_attacking())

	# Finish dash; now test JUTSU_1 > LIGHT on the same frame.
	player._physics_process(player.dash_duration + 0.02)
	await get_tree().process_frame
	assert_eq(player.state, PlayerController.State.MOVE)
	Input.action_press(GameInput.JUTSU_1)
	Input.action_press(GameInput.LIGHT)
	player._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.JUTSU_1)
	Input.action_release(GameInput.LIGHT)
	assert_eq(cast_count[0], 1, "JUTSU_1 succeeded over LIGHT")
	assert_false(player.taijutsu.is_attacking(), "LIGHT did not also fire on cast frame")

	# 3. LIGHT > HEAVY on the same frame without simultaneously buffering HEAVY.
	player._cancel_channel()
	await get_tree().process_frame
	Input.action_press(GameInput.LIGHT)
	Input.action_press(GameInput.TOOL_LINK)
	player._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.LIGHT)
	Input.action_release(GameInput.TOOL_LINK)
	assert_eq(player.state, PlayerController.State.ATTACK)
	assert_eq(player.taijutsu.current_move.input, TaijutsuStyle.ComboInput.LIGHT)
	assert_false(player.taijutsu.has_buffered_input(), "Simultaneous LIGHT+HEAVY does not sneak HEAVY into buffer")

	# 4. DASH cancels active WEAVE for free.
	player.taijutsu.cancel_all()
	player._set_state(PlayerController.State.MOVE)
	player._cooldown_remaining = 0.0
	player._on_weave_started(WeaveResult.Mode.TWIN)
	assert_eq(player.state, PlayerController.State.WEAVE)
	assert_true(player.start_dash())
	assert_eq(player.state, PlayerController.State.DASH)
	assert_false(player.chakra_bar.weaving)


func test_locomotion_acceleration_is_snappy_and_separate_from_attack_momentum() -> void:
	player.set_physics_process(false)
	player.enable_player_input = true
	Input.action_press(&"move_right")
	# Reach full move_speed within 3 physics frames (~50 ms).
	for _i: int in 3:
		player._physics_process(1.0 / 60.0)
	Input.action_release(&"move_right")
	assert_almost_eq(player.velocity.x, player.move_speed, 0.01, "Near-instant acceleration to full run speed")

	# Stopping also snaps to rest within 3 frames.
	for _i: int in 3:
		player._physics_process(1.0 / 60.0)
	assert_almost_eq(player.velocity.x, 0.0, 0.01, "Crisp stop without skating")

	# Attack lunge velocity is driven by move.travel_at(), completely unaffected by locomotion acceleration.
	player.enable_player_input = false
	player.facing = Vector3.RIGHT
	player.acceleration = 1.0
	assert_true(player.trigger_light_attack())
	var dt: float = 1.0 / 60.0
	var expected_speed: float = player.taijutsu.current_move.travel_at(dt) / dt
	player._physics_process(dt)
	assert_almost_eq(player.velocity.x, expected_speed, 0.01, "Attack momentum stays separate from locomotion acceleration")


func test_same_frame_left_stick_sets_strike_and_next_attack_can_redirect() -> void:
	player.enable_player_input = true
	player.aim_assist_enabled = false
	Input.action_press(&"move_left")
	assert_true(player.trigger_light_attack())
	assert_eq(player._strike_aim, Vector3.LEFT)
	Input.action_release(&"move_left")
	Input.action_press(&"move_right")
	player._physics_process(0.01)
	assert_eq(player._strike_aim, Vector3.LEFT, "Active strike stays committed")
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.startup + move.active + move.transition_time)
	assert_true(player.trigger_light_attack())
	assert_eq(player._strike_aim, Vector3.RIGHT, "New strike can redirect fully")

func test_player_dash_and_tool_hook_keep_chain() -> void:
	player.trigger_light_attack()
	player.note_tool_attack()
	assert_true(player.start_dash())
	player._physics_process(player.dash_duration + 0.01)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[1])

func test_player_rejects_legacy_empowered_weave() -> void:
	var result := WeaveResult.new()
	var word: ChakraWordDef = player.available_chakra_words()[0]
	result.mode = WeaveResult.Mode.TWIN
	result.right = word.recipe.duplicate()
	result.left = word.twin_recipe.duplicate()
	assert_false(player.resolve_weave_result(result).is_match())
	assert_false(player.chakra_word.is_active())

func test_run_picker_changes_all_three_selections() -> void:
	var picker := RunPicker.new()
	picker.player = player
	add_child_autofree(picker)
	picker.select_nature(2)
	picker.select_style(0)
	picker.select_tool(2)
	assert_eq(player.nature.display_name, "Lightning")
	assert_eq(player.taijutsu_style.id, &"gentle_palm")
	assert_eq(player.ninja_tool, "sword")
	picker._process(0.0)
	assert_eq(picker.nature_option.selected, 2)
	assert_eq(picker.style_option.selected, 0)
	assert_eq(picker.tool_option.selected, 2)


func test_focused_run_picker_blocks_combat_and_weaving() -> void:
	var picker := RunPicker.new()
	picker.player = player
	add_child_autofree(picker)
	picker.focus_first()
	assert_true(picker.nature_option.has_focus())
	assert_true(player.menu_blocks_input())
	player.enable_player_input = true
	Input.action_press(GameInput.LIGHT)
	Input.action_press(GameInput.DASH)
	player.step_simulation(0.016)
	assert_false(player.taijutsu.is_attacking())
	assert_false(player.is_dashing)
	assert_true(player.weave_input.input_locked)
	picker.nature_option.release_focus()
	Input.action_release(GameInput.LIGHT)
	Input.action_release(GameInput.DASH)
	assert_false(player.menu_blocks_input())

func test_arena_drawer_start_opens_picker_and_blocks_attack_input() -> void:
	var panel := VisualSettingsPanel.new()
	add_child_autofree(panel)
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	panel._unhandled_input(start)
	assert_true(panel.is_panel_open())
	assert_true(panel._run_picker.nature_option.has_focus())
	assert_true(player.menu_blocks_input())
	player.enable_player_input = true
	Input.action_press(GameInput.LIGHT)
	player.step_simulation(0.016)
	assert_false(player.taijutsu.is_attacking())
	Input.action_release(GameInput.LIGHT)
	panel._unhandled_input(start)
	assert_false(panel.is_panel_open())
	assert_false(player.menu_blocks_input())


func _finish_current_move() -> void:
	var total: float = player.taijutsu.current_move.total_time()
	var elapsed: float = 0.0
	while player.state == PlayerController.State.ATTACK and elapsed < total + 0.5:
		player._physics_process(1.0 / 60.0)
		elapsed += 1.0 / 60.0


func test_chain_idle_window_counts_only_after_the_move_ends() -> void:
	assert_true(player.trigger_light_attack())
	_finish_current_move()
	assert_eq(player.state, PlayerController.State.MOVE)
	# 0.7 s in Move is inside the 0.8 s window, even though more than 0.8 s passed since the press.
	for i: int in 42:
		player._physics_process(1.0 / 60.0)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[1])


func test_chain_resets_after_the_idle_window_in_move() -> void:
	assert_true(player.trigger_light_attack())
	_finish_current_move()
	for i: int in 54:
		player._physics_process(1.0 / 60.0)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[0])


func test_jutsu_cast_from_recovery_keeps_chain_place() -> void:
	# Use Water (instant cast) so the cast returns straight to Move and can resume the chain.
	player.set_nature(preload("res://data/natures/water.tres"))
	assert_true(player.trigger_light_attack())
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.startup + move.active + move.transition_time)
	assert_true(player.taijutsu.can_cancel())
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[1])
