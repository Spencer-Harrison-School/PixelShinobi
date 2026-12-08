extends GutTest
## T-131: the run posture layer. The spring is measured on its own; the pose is measured on the
## exported rig.
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const TICK: float = 1.0 / 60.0
const FORWARD: Vector2 = Vector2(0.0, 1.0)   # world x, z
const RIGHT: Vector2 = Vector2(-1.0, 0.0)    # the character's right when facing +Z


func _profile() -> RunPostureProfile:
	return RunPostureProfile.new()


func _player() -> PlayerController:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_physics_process(false)
	player.facing = Vector3(0.0, 0.0, 1.0)
	var posture: RunPosture = player.get_node(^"RunPosture") as RunPosture
	posture.set_physics_process(false)
	posture.profile = _profile()
	return player


func _posture(player: PlayerController) -> RunPosture:
	return player.get_node(^"RunPosture") as RunPosture


## Largest lean (degrees) reached after one kick, and the lean vector at that moment.
func _peak(dv: Vector2, profile: RunPostureProfile) -> Dictionary:
	var spring: RunPostureSpring = RunPostureSpring.new()
	spring.kick(dv, FORWARD, profile)
	var best: float = 0.0
	var at: Vector2 = Vector2.ZERO
	for _i: int in 120:
		spring.step(TICK, profile)
		if spring.lean.length() > best:
			best = spring.lean.length()
			at = spring.lean
	return {"degrees": rad_to_deg(best), "lean": at, "spring": spring}


func test_a_full_speed_cut_peaks_at_the_bank_angle_and_leans_into_it() -> void:
	var profile: RunPostureProfile = _profile()
	var peak: Dictionary = _peak(RIGHT * profile.reference_speed, profile)
	assert_almost_eq(float(peak["degrees"]), profile.bank_degrees, 0.6, "One kick peaks at the profile's angle")
	assert_gt((peak["lean"] as Vector2).normalized().dot(RIGHT), 0.99, "The body leans toward the new velocity")


func test_start_and_stop_lean_opposite_ways_at_their_own_angles() -> void:
	var profile: RunPostureProfile = _profile()
	var start: Dictionary = _peak(FORWARD * profile.reference_speed, profile)
	var stop: Dictionary = _peak(-FORWARD * profile.reference_speed, profile)
	assert_almost_eq(float(start["degrees"]), profile.launch_degrees, 0.4)
	assert_almost_eq(float(stop["degrees"]), profile.brake_degrees, 0.5)
	assert_gt((start["lean"] as Vector2).dot(FORWARD), 0.0, "A start plunges forward")
	assert_lt((stop["lean"] as Vector2).dot(FORWARD), 0.0, "A stop rears up")


func test_it_overshoots_once_then_settles_exactly_upright() -> void:
	var profile: RunPostureProfile = _profile()
	var spring: RunPostureSpring = RunPostureSpring.new()
	spring.kick(RIGHT * profile.reference_speed, FORWARD, profile)
	var furthest_back: float = 0.0
	for _i: int in 600:
		spring.step(TICK, profile)
		furthest_back = minf(furthest_back, spring.lean.dot(RIGHT))
	assert_lt(rad_to_deg(furthest_back), -0.3, "It swings a little past upright")
	assert_gt(rad_to_deg(furthest_back), -profile.bank_degrees * 0.25, "The swing back is small")
	assert_true(spring.is_upright(), "A still character is exactly the authored pose")


func test_stacked_kicks_never_pass_the_limit() -> void:
	var profile: RunPostureProfile = _profile()
	var spring: RunPostureSpring = RunPostureSpring.new()
	var worst: float = 0.0
	for i: int in 240:
		if i % 6 == 0:
			spring.kick(RIGHT * profile.reference_speed * 2.0, FORWARD, profile)
		spring.step(TICK, profile)
		worst = maxf(worst, spring.lean.length())
	assert_lte(rad_to_deg(worst), profile.max_degrees + 0.01)


func test_a_long_frame_does_not_blow_up() -> void:
	var profile: RunPostureProfile = _profile()
	var spring: RunPostureSpring = RunPostureSpring.new()
	spring.kick(RIGHT * profile.reference_speed, FORWARD, profile)
	spring.step(0.5, profile)
	assert_lte(rad_to_deg(spring.lean.length()), profile.max_degrees + 0.01)
	assert_true(is_finite(spring.lean.x) and is_finite(spring.lean_velocity.x))


func test_only_velocity_changes_while_running_kick_it() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _posture(player)
	posture.advance(TICK)
	posture.advance(TICK)
	# A lunge during an attack: no kick.
	player.state = PlayerController.State.ATTACK
	player.velocity = Vector3(12.0, 0.0, 0.0)
	posture.advance(TICK)
	assert_true(posture.spring.is_upright(), "Attack travel doesn't lean the body")
	# Back to the run: the first tick still carries the lunge and is skipped.
	player.state = PlayerController.State.MOVE
	player.velocity = Vector3.ZERO
	posture.advance(TICK)
	assert_true(posture.spring.is_upright(), "The tick a run begins is skipped")
	player.velocity = Vector3(-9.0, 0.0, 0.0)
	posture.advance(TICK)
	assert_false(posture.spring.is_upright(), "A cut while running kicks the spring")
	for _i: int in 5:
		posture.advance(TICK)
	assert_gt(posture.lean_degrees().x, 3.0, "Readout: banking to the character's right")


func test_it_never_changes_how_the_body_moves() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _posture(player)
	posture.advance(TICK)
	posture.advance(TICK)
	player.velocity = Vector3(4.0, 0.0, 7.0)
	var facing: Vector3 = player.facing
	var at: Vector3 = player.global_position
	for _i: int in 20:
		posture.advance(TICK)
	assert_eq(player.velocity, Vector3(4.0, 0.0, 7.0))
	assert_eq(player.facing, facing)
	assert_eq(player.global_position, at)


func test_disabled_leaves_the_pose_alone() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _posture(player)
	posture.profile.enabled = false
	posture.advance(TICK)
	posture.advance(TICK)
	player.velocity = Vector3(9.0, 0.0, 0.0)
	posture.advance(TICK)
	assert_true(posture.spring.is_upright())
	assert_eq(posture.modifier().lean, Vector2.ZERO)


func test_the_modifier_runs_ahead_of_the_cloth() -> void:
	var player: PlayerController = _player()
	var skeleton: Skeleton3D = player.animator._skeleton
	var mine: int = _posture(player).modifier().get_index()
	for child: Node in skeleton.get_children():
		if child is SkeletonModifier3D and child != _posture(player).modifier():
			assert_lt(mine, child.get_index(), "%s works from the leaned pose" % child.name)


## Seek the run, optionally lean it, and return world origins and bases of the named bones.
func _pose(player: PlayerController, phase: float, lean: Vector2) -> Dictionary:
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	ap.play(&"run", 0.0)
	var at: float = ap.get_animation(&"run").length * phase
	# Start from rest and seek away and back, so nothing of the last lean is left (in game the
	# skeleton restores the sampled pose itself after its modifiers run).
	skeleton.reset_bone_poses()
	ap.seek(at + 0.004, true)
	ap.seek(at, true)
	if lean != Vector2.ZERO:
		RunPostureModifier.apply_lean(skeleton, lean, _posture(player).profile, player.global_position.y)
	var out: Dictionary = {}
	for bone: String in ["Hips", "Chest", "Head", "Toe_L", "Toe_R"]:
		out[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return out


func test_the_planted_foot_stays_put_and_the_head_stays_leveller_than_the_chest() -> void:
	var player: PlayerController = _player()
	var profile: RunPostureProfile = _posture(player).profile
	var leans: Array[Vector2] = [
		RIGHT * deg_to_rad(profile.bank_degrees),
		-RIGHT * deg_to_rad(profile.bank_degrees),
		-FORWARD * deg_to_rad(profile.brake_degrees),
		FORWARD * deg_to_rad(profile.launch_degrees),
	]
	var worst_foot: float = 0.0
	for step: int in 20:
		var phase: float = float(step) / 20.0
		var clean: Dictionary = _pose(player, phase, Vector2.ZERO)
		var left: Vector3 = (clean["Toe_L"] as Transform3D).origin
		var right: Vector3 = (clean["Toe_R"] as Transform3D).origin
		var planted: String = "Toe_L" if left.y < right.y else "Toe_R"
		if minf(left.y, right.y) > player.global_position.y + 0.06:
			continue # flight: nothing is planted
		for lean: Vector2 in leans:
			var leaned: Dictionary = _pose(player, phase, lean)
			var moved: float = (leaned[planted] as Transform3D).origin.distance_to((clean[planted] as Transform3D).origin)
			worst_foot = maxf(worst_foot, moved)
			var chest_turn: float = (clean["Chest"] as Transform3D).basis.get_rotation_quaternion().angle_to(
				(leaned["Chest"] as Transform3D).basis.get_rotation_quaternion())
			var head_turn: float = (clean["Head"] as Transform3D).basis.get_rotation_quaternion().angle_to(
				(leaned["Head"] as Transform3D).basis.get_rotation_quaternion())
			assert_almost_eq(chest_turn, lean.length(), 0.01, "The chest carries the whole lean")
			assert_lt(head_turn, chest_turn * 0.6, "The head turns back toward level")
			var head_shift: Vector3 = (leaned["Head"] as Transform3D).origin - (clean["Head"] as Transform3D).origin
			if absf(lean.dot(RIGHT)) > 0.0:
				assert_gt(Vector2(head_shift.x, head_shift.z).dot(lean.normalized()), 0.05, "A bank carries the head sideways")
			else:
				# The run torso is already near level, so a pitch shows as the head dropping or lifting.
				assert_gt(-head_shift.y * signf(lean.dot(FORWARD)), 0.02, "A plunge drops the head; a rear-up lifts it")
	gut.p("Planted toe moved at most %.1f cm at the default peak angles" % (worst_foot * 100.0))
	assert_lt(worst_foot, 0.05, "The planted foot stays within one game pixel")


# --- T-132: turn follow-through and speed posture ---


## Run the posture through a snap turn from +Z to `to`, and return it.
func _turn(player: PlayerController, to: Vector3) -> RunPosture:
	var posture: RunPosture = _posture(player)
	posture.advance(TICK)
	posture.advance(TICK)
	player.facing = to
	posture.advance(TICK)
	return posture


func test_a_cut_leaves_the_body_on_the_old_heading_then_catches_up() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _turn(player, Vector3(1.0, 0.0, 0.0))
	var first: float = absf(rad_to_deg(posture.turn_lag))
	assert_between(first, 55.0, 90.0, "One tick after a 90 degree cut the body still trails most of it")
	for _i: int in 11:
		posture.advance(TICK)
	assert_lt(absf(rad_to_deg(posture.turn_lag)), 3.0, "On the new heading within 0.2 s")
	for _i: int in 30:
		posture.advance(TICK)
	assert_eq(posture.turn_lag, 0.0, "And then exactly on it")


func test_the_trail_points_back_at_the_old_heading() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _turn(player, Vector3(1.0, 0.0, 0.0))
	# Heading yaw went from 0 to +90 degrees; the body is held back toward 0.
	assert_lt(posture.turn_lag, 0.0)
	var other: PlayerController = _player()
	assert_gt(_turn(other, Vector3(-1.0, 0.0, 0.0)).turn_lag, 0.0)


func test_a_reversal_is_capped() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _turn(player, Vector3(0.0, 0.0, -1.0))
	assert_lte(absf(rad_to_deg(posture.turn_lag)), posture.profile.turn_follow_max_degrees + 0.01)


func test_leaving_the_run_drops_the_trail_at_once() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _turn(player, Vector3(1.0, 0.0, 0.0))
	assert_ne(posture.turn_lag, 0.0)
	player.state = PlayerController.State.ATTACK
	player.facing = Vector3(0.0, 0.0, -1.0) # the strike snaps to its target
	posture.advance(TICK)
	assert_eq(posture.turn_lag, 0.0, "A strike faces its target on its first frame")
	assert_eq(posture.modifier().turn_lag, 0.0)
	# Coming back to the run facing somewhere new doesn't trail from the strike's aim.
	player.state = PlayerController.State.MOVE
	posture.advance(TICK)
	assert_eq(posture.turn_lag, 0.0)


func test_zero_follow_time_turns_with_the_stick() -> void:
	var player: PlayerController = _player()
	_posture(player).profile.turn_follow_time = 0.0
	assert_eq(_turn(player, Vector3(1.0, 0.0, 0.0)).turn_lag, 0.0)


## World yaw (radians) of a bone's forward (+Z of the clean pose's frame is compared, so only
## differences matter).
func _yaw_between(a: Transform3D, b: Transform3D) -> float:
	var turned: Basis = b.basis.orthonormalized() * a.basis.orthonormalized().inverse()
	var forward: Vector3 = turned * Vector3(0.0, 0.0, 1.0)
	return atan2(forward.x, forward.z)


func test_eyes_then_shoulders_then_hips() -> void:
	var player: PlayerController = _player()
	var skeleton: Skeleton3D = player.animator._skeleton
	var profile: RunPostureProfile = _posture(player).profile
	var clean: Dictionary = _pose(player, 0.3, Vector2.ZERO)
	var lag: float = deg_to_rad(40.0)
	RunPostureModifier.apply_turn(skeleton, lag, profile)
	var turned: Dictionary = {}
	for bone: String in ["Hips", "Chest", "Head", "Toe_L"]:
		turned[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	var hips: float = rad_to_deg(_yaw_between(clean["Hips"], turned["Hips"]))
	var chest: float = rad_to_deg(_yaw_between(clean["Chest"], turned["Chest"]))
	var head: float = rad_to_deg(_yaw_between(clean["Head"], turned["Head"]))
	assert_almost_eq(hips, 40.0, 0.5, "The hips trail the whole way")
	assert_almost_eq(chest, 40.0 * (1.0 - profile.chest_lead), 0.5, "The chest is part of the way round")
	assert_almost_eq(head, 40.0 * (1.0 - profile.head_lead), 0.5, "The head is nearly on the new heading")
	assert_almost_eq((turned["Hips"] as Transform3D).origin, (clean["Hips"] as Transform3D).origin, Vector3.ONE * 0.0001,
		"The hips turn on the spot")


func test_the_run_stands_up_as_it_slows_and_only_in_the_run_clip() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _posture(player)
	var profile: RunPostureProfile = posture.profile
	player.animator.play_locomotion(true)
	assert_eq(player.animator.current_animation_name(), &"run")
	player.velocity = Vector3(0.0, 0.0, profile.reference_speed)
	for _i: int in 60:
		posture.advance(TICK)
	assert_eq(posture.speed_pitch, 0.0, "At the authored speed the clip is left alone")
	player.velocity = Vector3(0.0, 0.0, profile.reference_speed / 3.0)
	for _i: int in 90:
		posture.advance(TICK)
	assert_almost_eq(rad_to_deg(posture.speed_pitch), -profile.slow_upright_degrees * 2.0 / 3.0, 0.1,
		"A slow run stands the torso up")
	assert_lt(posture.modifier().speed_lean.dot(FORWARD), 0.0, "Applied backward along the facing")
	player.velocity = Vector3(0.0, 0.0, profile.reference_speed * 4.0)
	for _i: int in 90:
		posture.advance(TICK)
	assert_almost_eq(rad_to_deg(posture.speed_pitch), profile.fast_lean_max_degrees, 0.1, "A fast run leans further, to a limit")
	player.animator.play_locomotion(false)
	player.velocity = Vector3.ZERO
	for _i: int in 90:
		posture.advance(TICK)
	assert_eq(posture.speed_pitch, 0.0, "Idle keeps its own pose")


func test_the_speed_posture_leaves_the_hips_and_feet_alone() -> void:
	var player: PlayerController = _player()
	var skeleton: Skeleton3D = player.animator._skeleton
	var profile: RunPostureProfile = _posture(player).profile
	for step: int in 10:
		var phase: float = float(step) / 10.0
		var clean: Dictionary = _pose(player, phase, Vector2.ZERO)
		RunPostureModifier.apply_lean(skeleton, -FORWARD * deg_to_rad(profile.slow_upright_degrees), profile, 0.0, 0.0)
		for bone: String in ["Hips", "Toe_L", "Toe_R"]:
			var now: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
			assert_almost_eq(now.origin, (clean[bone] as Transform3D).origin, Vector3.ONE * 0.0001, "%s stays put" % bone)
		var chest: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Chest"))
		var stood: float = (clean["Chest"] as Transform3D).basis.get_rotation_quaternion().angle_to(chest.basis.get_rotation_quaternion())
		assert_almost_eq(rad_to_deg(stood), profile.slow_upright_degrees, 0.5, "The spine and chest take all of it")


# --- T-133: stride warping ---

const PACES: Array[float] = [0.4, 0.7, 1.0, 1.3, 1.6]


## A player whose animator has the profile's stride settings.
func _stride_player() -> PlayerController:
	var player: PlayerController = _player()
	_posture(player).advance(TICK)
	return player


func test_rate_times_stride_carries_the_speed() -> void:
	var player: PlayerController = _stride_player()
	var animator: PlayerAnimator = player.animator
	for pace: float in PACES:
		var speed: float = pace * animator.run_cycle_speed
		assert_almost_eq(animator.run_rate_for(speed) * animator.run_stride_for(speed), pace, 0.0005, "pace %.1f" % pace)
	var slow: float = 0.4 * animator.run_cycle_speed
	assert_gt(animator.run_rate_for(slow), 0.5, "A slow run steps faster than slow motion")
	assert_lt(animator.run_stride_for(slow), 0.8, "with shorter steps")
	var fast: float = 1.6 * animator.run_cycle_speed
	assert_lte(animator.run_rate_for(fast), animator.run_rate_range.y)
	assert_gt(animator.run_stride_for(fast), 1.05, "A fast run reaches further")
	assert_almost_eq(animator.run_stride_for(animator.run_cycle_speed), 1.0, 0.0001, "The authored speed is the clip's stride")


func test_with_the_stride_off_the_rate_is_what_it_was() -> void:
	var player: PlayerController = _player()
	var animator: PlayerAnimator = player.animator
	for share_off: bool in [true, false]:
		if share_off:
			_posture(player).profile.stride_share = 0.0
		else:
			_posture(player).profile.stride_share = 0.45
			_posture(player).profile.enabled = false
		_posture(player).advance(TICK)
		for pace: float in PACES:
			var speed: float = pace * animator.run_cycle_speed
			assert_almost_eq(animator.run_rate_for(speed), clampf(pace, animator.run_rate_range.x, animator.run_rate_range.y), 0.0001)
			assert_eq(animator.run_stride_for(speed), 1.0)
		assert_eq(_posture(player).stride, 1.0)


func test_the_stride_is_only_warped_in_the_run_clip() -> void:
	var player: PlayerController = _stride_player()
	var posture: RunPosture = _posture(player)
	player.velocity = Vector3(0.0, 0.0, 3.0)
	posture.advance(TICK)
	assert_eq(posture.stride, 1.0, "Idle keeps its feet")
	player.animator.play_locomotion(true)
	posture.advance(TICK)
	assert_lt(posture.stride, 0.8)
	assert_eq(posture.modifier().stride, posture.stride)


## Skeleton-space origins of the leg joints at a 60 fps frame of the run, warped by `stride`.
func _legs(player: PlayerController, frame: int, stride: float) -> Dictionary:
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	var length: float = ap.get_animation(&"run").length
	skeleton.reset_bone_poses()
	ap.play(&"run", 0.0)
	ap.seek(fposmod(float(frame) / 60.0 + 0.004, length), true)
	ap.seek(fposmod(float(frame) / 60.0, length), true)
	RunPostureModifier.apply_stride(skeleton, stride, _posture(player).profile)
	var out: Dictionary = {}
	for bone: String in ["Thigh_L", "Shin_L", "Foot_L", "Toe_L", "Thigh_R", "Shin_R", "Foot_R", "Toe_R"]:
		out[bone] = skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	return out


func test_planted_feet_keep_the_ground_speed_at_every_pace() -> void:
	var player: PlayerController = _stride_player()
	var animator: PlayerAnimator = player.animator
	var frames: int = roundi(animator._anim_player.get_animation(&"run").length * 60.0)
	var ground: float = INF
	for frame: int in frames:
		var clean: Dictionary = _legs(player, frame, 1.0)
		ground = minf(ground, minf((clean["Toe_L"] as Vector3).y, (clean["Toe_R"] as Vector3).y))
	for pace: float in PACES:
		var speed: float = pace * animator.run_cycle_speed
		var rate: float = animator.run_rate_for(speed)
		var stride: float = animator.run_stride_for(speed)
		var worst: float = 0.0
		var samples: int = 0
		for frame: int in frames - 1:
			var clean_a: Dictionary = _legs(player, frame, 1.0)
			var clean_b: Dictionary = _legs(player, frame + 1, 1.0)
			var warped_a: Dictionary = _legs(player, frame, stride)
			var warped_b: Dictionary = _legs(player, frame + 1, stride)
			for side: String in ["L", "R"]:
				var toe: String = "Toe_" + side
				# The ball wobbles a few cm through a stance (the IK leg is not perfectly planar).
				if (clean_a[toe] as Vector3).y > ground + 0.04 or (clean_b[toe] as Vector3).y > ground + 0.04:
					continue
				# One clip frame lasts (1/60)/rate seconds of play.
				var foot_speed: float = -((warped_b[toe] as Vector3).z - (warped_a[toe] as Vector3).z) * 60.0 * rate
				# The clip's own foot at this frame, at the authored speed. The warp must carry exactly
				# that to the new pace: it adds no slide of its own.
				var clip_speed: float = -((clean_b[toe] as Vector3).z - (clean_a[toe] as Vector3).z) * 60.0
				worst = maxf(worst, absf(foot_speed - clip_speed * pace) / speed)
				samples += 1
				for leg: Dictionary in [warped_a, warped_b]:
					assert_almost_eq((leg["Thigh_" + side] as Vector3).distance_to(leg["Shin_" + side] as Vector3),
						(clean_a["Thigh_" + side] as Vector3).distance_to(clean_a["Shin_" + side] as Vector3), 0.002, "Thigh length kept")
					assert_almost_eq((leg["Shin_" + side] as Vector3).distance_to(leg["Foot_" + side] as Vector3),
						(clean_a["Shin_" + side] as Vector3).distance_to(clean_a["Foot_" + side] as Vector3), 0.002, "Shin length kept")
		gut.p("pace %.1f: rate %.2f, stride %.2f, the warp adds at most %.2f%% of slide to the planted foot (%d samples)" % [
			pace, rate, stride, worst * 100.0, samples])
		assert_gt(samples, 4)
		assert_lt(worst, 0.01, "Planted feet match the ground at pace %.1f as well as the clip does" % pace)


func test_knees_keep_bending_forward_through_the_whole_cycle() -> void:
	var player: PlayerController = _stride_player()
	var range: Vector2 = _posture(player).profile.stride_range
	var frames: int = roundi(player.animator._anim_player.get_animation(&"run").length * 60.0)
	for stride: float in [range.x, range.y]:
		for frame: int in frames:
			var clean: Dictionary = _legs(player, frame, 1.0)
			var warped: Dictionary = _legs(player, frame, stride)
			for side: String in ["L", "R"]:
				var bends: Array[Vector3] = []
				for leg: Dictionary in [clean, warped]:
					var hip: Vector3 = leg["Thigh_" + side]
					var line: Vector3 = ((leg["Foot_" + side] as Vector3) - hip).normalized()
					var knee: Vector3 = (leg["Shin_" + side] as Vector3) - hip
					bends.append(knee - line * knee.dot(line))
				if bends[0].length() > 0.02 and bends[1].length() > 0.02:
					assert_gt(bends[0].normalized().dot(bends[1].normalized()), 0.5,
						"stride %.2f frame %d %s: the knee stays on its side of the leg" % [stride, frame, side])


# --- T-134: the game clock, stride easing, readout ---


func test_a_player_advances_the_layer_from_its_own_clock() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _posture(player)
	assert_true(posture.on_game_clock())
	assert_false(posture.is_physics_processing(), "Physics time would count the same tick twice")
	posture.advance(TICK)
	posture.advance(TICK)
	player.velocity = Vector3(9.0, 0.0, 0.0)
	player.animator.tick(TICK)
	assert_false(posture.spring.is_upright(), "The animator's tick drives the layer")
	var moving: Vector2 = posture.spring.lean
	# Full hit stop: the clock stands still, and so does the lean.
	for _i: int in 10:
		player.animator.tick(0.0)
	assert_eq(posture.spring.lean, moving, "Frozen with everything else in hit stop")
	# Slow motion: ten quarter ticks are two and a half whole ones.
	var slow: RunPostureSpring = RunPostureSpring.new()
	slow.lean = posture.spring.lean
	slow.lean_velocity = posture.spring.lean_velocity
	slow.step(TICK * 2.5, posture.profile)
	for _i: int in 10:
		player.animator.tick(TICK * 0.25)
	assert_almost_eq(posture.spring.lean, slow.lean, Vector2.ONE * 0.00001, "Slowed with everything else in slow motion")


func test_a_body_without_an_animator_uses_physics_time() -> void:
	var body: CharacterBody3D = CharacterBody3D.new()
	var posture: RunPosture = RunPosture.new()
	posture.profile = _profile()
	body.add_child(posture)
	add_child_autofree(body)
	assert_false(posture.on_game_clock())
	assert_true(posture.is_physics_processing())
	posture.set_physics_process(false)
	posture.advance(TICK)
	body.velocity = Vector3(9.0, 0.0, 0.0)
	posture.advance(TICK)
	assert_false(posture.spring.is_upright(), "It leans from velocity alone")
	assert_eq(posture.stride, 1.0)


func test_the_stride_eases_inside_the_run_and_snaps_at_its_edges() -> void:
	var player: PlayerController = _stride_player()
	var posture: RunPosture = _posture(player)
	var animator: PlayerAnimator = player.animator
	animator.play_locomotion(true)
	player.velocity = Vector3(0.0, 0.0, animator.run_cycle_speed)
	posture.advance(TICK)
	assert_eq(posture.stride, 1.0)
	# The speed dips for one tick, as on a hard cut.
	player.velocity = Vector3(0.0, 0.0, animator.run_cycle_speed * 0.5)
	posture.advance(TICK)
	var most: float = posture.profile.stride_slew * TICK
	assert_almost_eq(posture.stride, 1.0 - most, 0.0001, "One tick moves the stride by its slew, no more")
	player.velocity = Vector3(0.0, 0.0, animator.run_cycle_speed)
	posture.advance(TICK)
	assert_eq(posture.stride, 1.0)
	# A held slow speed still gets all the way there.
	player.velocity = Vector3(0.0, 0.0, animator.run_cycle_speed * 0.4)
	for _i: int in 30:
		posture.advance(TICK)
	assert_almost_eq(posture.stride, animator.run_stride_for(animator.run_cycle_speed * 0.4), 0.0001)
	# Leaving the run: the next clip gets its own legs at once.
	animator.play_locomotion(false)
	posture.advance(TICK)
	assert_eq(posture.stride, 1.0)
	# Entering it at a slow speed: no easing in from the clip's stride.
	animator.play_locomotion(true)
	posture.advance(TICK)
	assert_almost_eq(posture.stride, animator.run_stride_for(animator.run_cycle_speed * 0.4), 0.0001)


func test_the_readout_names_every_part() -> void:
	var player: PlayerController = _stride_player()
	var text: String = _posture(player).readout()
	for part: String in ["bank", "pitch", "trail", "stride", "rate"]:
		assert_string_contains(text, part)


# --- After T-130 (jump) merged ---


func test_a_jump_takes_no_kicks_and_the_lean_tips_about_the_lifted_feet() -> void:
	var player: PlayerController = _player()
	var posture: RunPosture = _posture(player)
	posture.advance(TICK)
	posture.advance(TICK)
	player.state = PlayerController.State.JUMP
	player.velocity = Vector3(9.0, 0.0, 0.0)
	player.facing = Vector3(1.0, 0.0, 0.0)
	posture.advance(TICK)
	assert_true(posture.spring.is_upright(), "Steering in the air doesn't kick the lean")
	assert_eq(posture.turn_lag, 0.0, "or trail the turn")
	assert_eq(posture.stride, 1.0, "and the jump clips keep their own legs")
	# The jump lifts the model, not the body.
	player.visual.position.y = 1.2
	posture.advance(TICK)
	assert_almost_eq(posture.modifier().ground_y, player.global_position.y + 1.2, 0.0001,
		"What lean is left tips about the point under the lifted feet")
