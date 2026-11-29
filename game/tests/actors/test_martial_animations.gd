extends GutTest
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")

func test_both_libraries_have_complete_valid_authored_clips() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	# Wind Step is the hand-authored sakuga kick set (T-038); Wing Chun keeps the twelve-move library.
	var expected_moves: Dictionary = {"wind_step": 4, "wing_chun": 12, "gentle_palm": 4}
	var expected_lights: Dictionary = {"wind_step": 3, "wing_chun": 8, "gentle_palm": 3}
	for path: String in ["wind_step", "wing_chun", "gentle_palm"]:
		var style: TaijutsuStyle = load("res://data/taijutsu/%s.tres" % path) as TaijutsuStyle
		assert_eq(style.validation_errors().size(), 0, str(style.validation_errors()))
		assert_eq(style.moves.size(), expected_moves[path])
		var lights: int = 0
		for move: TaijutsuMove in style.moves:
			if move.input == TaijutsuStyle.ComboInput.LIGHT:
				lights += 1
			assert_true(player.animator.has_clip(move.animation), String(move.animation))
			player.animator.play_move(move)
			for fraction: float in [0.0, 0.2, 0.35, 0.5, 0.8, 1.0]:
				player.animator.sync_move(move, fraction * move.total_time(), 1.0 / 60.0)
				var skeleton: Skeleton3D = player.animator._skeleton
				for bone: int in skeleton.get_bone_count():
					assert_true(skeleton.get_bone_global_pose(bone).is_finite())
		assert_eq(lights, expected_lights[path])


func test_wind_step_lights_chain_one_two_three_then_restart() -> void:
	var style: TaijutsuStyle = load("res://data/taijutsu/wind_step.tres") as TaijutsuStyle
	var router := TaijutsuRouter.new(style)
	var seen: Array[StringName] = []
	for i: int in 4:
		assert_true(router.press_light())
		seen.append(router.current_move.id)
		router.advance(router.current_move.startup + router.current_move.active + router.current_move.transition_time + 0.001)
	assert_eq(seen, [&"light_1", &"light_2", &"light_3", &"light_1"] as Array[StringName])

func test_every_compatible_transition_can_chain_without_a_missing_clip() -> void:
	for path: String in ["wind_step", "wing_chun", "gentle_palm"]:
		var style: TaijutsuStyle = load("res://data/taijutsu/%s.tres" % path) as TaijutsuStyle
		for previous: TaijutsuMove in style.moves:
			for kind: int in [0, 1]:
				var next: TaijutsuMove = TaijutsuSelector.choose(style, kind as TaijutsuStyle.ComboInput, previous.exit_stance)
				assert_not_null(next)
				assert_true(next.entry_stances.has(previous.exit_stance))


func test_spin_finisher_keeps_momentum_through_the_kick() -> void:
	# The heel must keep sweeping around the body across the contact window: no authored hang.
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var animator: PlayerAnimator = player.animator
	var clip: Animation = animator._anim_player.get_animation(&"light_3")
	animator._anim_player.play(&"light_3")
	var skeleton: Skeleton3D = animator._skeleton
	var foot: int = skeleton.find_bone("Foot_R")
	var previous: float = NAN
	for i: int in range(48, 62):
		animator._anim_player.seek(clip.length * float(i) / 100.0, true)
		var origin: Vector3 = skeleton.get_bone_global_pose(foot).origin
		var angle: float = rad_to_deg(atan2(origin.x, origin.z))
		if not is_nan(previous):
			assert_gt(angle - previous, 3.0, "Heel stalls near %.2f" % (float(i) / 100.0))
		previous = angle


func test_gentle_palm_chains_open_pierce_double_then_restarts() -> void:
	var style: TaijutsuStyle = load("res://data/taijutsu/gentle_palm.tres") as TaijutsuStyle
	var router := TaijutsuRouter.new(style)
	var seen: Array[StringName] = []
	for i: int in 4:
		assert_true(router.press_light())
		seen.append(router.current_move.id)
		router.advance(router.current_move.startup + router.current_move.active + router.current_move.transition_time + 0.001)
	assert_eq(seen, [&"gp_opening_palm", &"gp_piercing_palm", &"gp_double_palm", &"gp_opening_palm"] as Array[StringName])


func test_gentle_palm_clips_hand_off_poses_seamlessly() -> void:
	# Each palm ends on the next one's first pose, and the double palm returns to the opening stance.
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	var sample := func(clip: StringName, at_end: bool) -> Array[Vector3]:
		ap.play(clip)
		ap.seek(ap.get_animation(clip).length if at_end else 0.0, true)
		var points: Array[Vector3] = []
		for bone: String in ["Hand_L", "Hand_R", "Foot_L", "Foot_R", "Head"]:
			points.append(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
		return points
	var chain: Array[StringName] = [&"gp_opening_palm", &"gp_piercing_palm", &"gp_double_palm", &"gp_opening_palm"]
	for i: int in 3:
		var end: Array[Vector3] = sample.call(chain[i], true)
		var start: Array[Vector3] = sample.call(chain[i + 1], false)
		for j: int in end.size():
			assert_lt(end[j].distance_to(start[j]), 0.02, "%s -> %s joint %d" % [chain[i], chain[i + 1], j])


func test_double_palm_turn_flows_one_way_without_stalling() -> void:
	# The palm change must keep turning the same way from the piercing palm into the push.
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	var hips: int = skeleton.find_bone("Hips")
	ap.play(&"gp_double_palm")
	var length: float = ap.get_animation(&"gp_double_palm").length
	var previous: float = NAN
	var total: float = 0.0
	for i: int in range(0, 26):
		ap.seek(length * float(i) / 50.0, true)
		var forward: Vector3 = skeleton.get_bone_global_pose(hips).basis.z
		var angle: float = atan2(forward.x, forward.z)
		if not is_nan(previous):
			var step: float = wrapf(angle - previous, -PI, PI)
			assert_lt(step, -0.02, "Turn stalls or reverses near %.2f" % (float(i) / 50.0))
			total += step
		previous = angle
	assert_lt(rad_to_deg(total), -200.0, "Palm change should turn most of a circle before the push")


func test_mocap_roundhouse_keeps_the_support_foot_planted_and_kicks_high_forward() -> void:
	# T-041: mocap_light_1 is solved from a captured roundhouse. The support foot must stay on the
	# floor while the kicking foot rises above the hips in front of the body.
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	assert_true(ap.has_animation(&"mocap_light_1"), "Mocap clip is in the GLB")
	var length: float = ap.get_animation(&"mocap_light_1").length
	ap.play(&"mocap_light_1")
	var support: int = skeleton.find_bone("Foot_L")
	var kick: int = skeleton.find_bone("Foot_R")
	var hips: int = skeleton.find_bone("Hips")
	ap.seek(0.0, true)
	var ground: float = skeleton.get_bone_global_pose(support).origin.y
	var best: Vector3 = Vector3.ZERO
	for i: int in range(0, 71, 2):
		ap.seek(length * float(i) / 100.0, true)
		assert_almost_eq(skeleton.get_bone_global_pose(support).origin.y, ground, 0.03,
			"Support foot leaves the floor near %.2f" % (float(i) / 100.0))
		var foot: Vector3 = skeleton.get_bone_global_pose(kick).origin
		if foot.y > best.y:
			best = foot
	ap.seek(length * 0.38, true)
	assert_gt(best.y, skeleton.get_bone_global_pose(hips).origin.y, "Kick rises above the hips")
	assert_gt(best.z, 0.5, "Kick extends in front of the body")


func test_mocap_cross_is_a_review_clip_that_punches_forward() -> void:
	# T-045: the captured rear cross is in the GLB for review only, not in any style.
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	assert_true(ap.has_animation(&"mocap_cross_r"), "Cross capture is in the GLB")
	for path: String in ["wind_step", "wing_chun", "gentle_palm"]:
		var style: TaijutsuStyle = load("res://data/taijutsu/%s.tres" % path) as TaijutsuStyle
		for move: TaijutsuMove in style.moves:
			assert_ne(move.animation, &"mocap_cross_r", "Review-only clip stays out of %s" % path)
	ap.play(&"mocap_cross_r")
	var length: float = ap.get_animation(&"mocap_cross_r").length
	var hand: int = skeleton.find_bone("Hand_R")
	var reach: float = 0.0
	for i: int in range(0, 101, 4):
		ap.seek(length * float(i) / 100.0, true)
		reach = maxf(reach, skeleton.get_bone_global_pose(hand).origin.z)
	assert_gt(reach, 0.4, "The rear hand drives out in front of the body")
