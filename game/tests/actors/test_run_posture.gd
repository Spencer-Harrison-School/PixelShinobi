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
