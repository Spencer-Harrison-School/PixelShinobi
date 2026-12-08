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
