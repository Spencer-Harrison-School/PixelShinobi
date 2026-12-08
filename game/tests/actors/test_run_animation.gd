extends GutTest
## T-109: measure exported motion, handoffs and layered/interruptible presentation.
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const BONES: Array[String] = ["Hips", "Neck", "Chest", "Hand_L", "Hand_R", "Toe_L", "Toe_R"]


func _player() -> PlayerController:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	return player


func _sample(player: PlayerController, clip: StringName, phase: float) -> Dictionary:
	var ap: AnimationPlayer = player.animator._anim_player
	var sk: Skeleton3D = player.animator._skeleton
	ap.play(clip, 0.0)
	ap.seek(ap.get_animation(clip).length * phase, true)
	var pose: Dictionary = {}
	for bone: String in BONES:
		pose[bone] = sk.get_bone_global_pose(sk.find_bone(bone)).origin
	return pose


func test_arms_drive_against_the_opposite_steps() -> void:
	var player: PlayerController = _player()
	for phase: float in [0.0, 0.5]:
		var pose: Dictionary = _sample(player, &"run", phase)
		var hands: float = (pose["Hand_L"] as Vector3).z - (pose["Hand_R"] as Vector3).z
		var feet: float = (pose["Toe_R"] as Vector3).z - (pose["Toe_L"] as Vector3).z
		assert_gt(hands * feet, 0.15, "Opposite hand and reaching foot drive forward together")
	for side: String in ["L", "R"]:
		var front: float = -INF
		var back: float = INF
		var frames: int = roundi(player.animator._anim_player.get_animation(&"run").length * 60.0)
		for frame: int in frames:
			var pose: Dictionary = _sample(player, &"run", float(frame) / float(frames))
			var offset: float = (pose["Hand_" + side] as Vector3).z - (pose["Chest"] as Vector3).z
			front = maxf(front, offset)
			back = minf(back, offset)
		assert_gt(front, 0.15, "%s hand clearly drives in front of chest" % side)
		assert_lt(back, -0.08, "%s hand drives behind chest" % side)
		assert_gt(front - back, 0.45, "The swing reads at gameplay zoom")


func test_launch_and_dash_handoffs_include_the_new_arm_pose() -> void:
	var player: PlayerController = _player()
	for clip: StringName in [&"run_launch", &"dash"]:
		var phase: float = player.animator.launch_run_entry_phase if clip == &"run_launch" else player.animator.dash_run_entry_phase
		var end: Dictionary = _sample(player, clip, 1.0)
		var entry: Dictionary = _sample(player, &"run", phase)
		for bone: String in BONES:
			assert_lt((end[bone] as Vector3).distance_to(entry[bone] as Vector3), 0.025,
				"%s %s hands over continuously" % [clip, bone])


func test_launch_opens_from_compression_and_stop_rebounds_then_settles() -> void:
	var player: PlayerController = _player()
	var load_pose: Dictionary = _sample(player, &"run_launch", 0.0)
	var push: Dictionary = _sample(player, &"run_launch", 0.45)
	assert_gt((push["Hips"] as Vector3).y - (load_pose["Hips"] as Vector3).y, 0.07,
		"Brief compression opens into the initial drive")
	var plant: Dictionary = _sample(player, &"dash_land", 0.16)
	var down: Dictionary = _sample(player, &"dash_land", 0.36)
	var rebound: Dictionary = _sample(player, &"dash_land", 0.66)
	var settle: Dictionary = _sample(player, &"dash_land", 1.0)
	assert_lt((down["Hips"] as Vector3).y, (plant["Hips"] as Vector3).y - 0.04)
	assert_gt((rebound["Hips"] as Vector3).y, (down["Hips"] as Vector3).y + 0.05)
	assert_lt((settle["Hips"] as Vector3).y, (rebound["Hips"] as Vector3).y - 0.025)
	# Unit bone/model scales preserve volume, attachments and proportions throughout.
	var sk: Skeleton3D = player.animator._skeleton
	for clip: StringName in [&"run_launch", &"run", &"dash_land"]:
		var scale_error: float = 0.0
		for frame: int in 24:
			_sample(player, clip, float(frame) / 24.0)
			for bone: int in sk.get_bone_count():
				scale_error = maxf(scale_error, sk.get_bone_pose_scale(bone).distance_to(Vector3.ONE))
		assert_lt(scale_error, 0.0001, "%s preserves bone scales throughout" % clip)
	assert_eq(player.animator.model_root.scale, Vector3.ONE)


func test_weave_and_wire_replace_swinging_arms_over_running_legs() -> void:
	var player: PlayerController = _player()
	var animator: PlayerAnimator = player.animator
	var sk: Skeleton3D = animator._skeleton
	for upper: StringName in [&"weave_up", &"tool_giant_wire_hold"]:
		animator.play_locomotion(true)
		animator.tick(0.1)
		if upper == &"weave_up":
			animator.play_weave_sign(Sign.UP)
		else:
			animator.update_wire_hold(true, true, 4.5)
		animator.update_weave_locomotion(true, 4.5)
		animator.tick(0.18)
		var arm: int = sk.find_bone("UpperArm_L")
		var leg: int = sk.find_bone("Thigh_R")
		var layered_arm: Transform3D = sk.get_bone_pose(arm)
		var layered_leg: Transform3D = sk.get_bone_pose(leg)
		_sample(player, upper, animator._weave_elapsed / animator._anim_player.get_animation(upper).length)
		assert_almost_eq(layered_arm.basis.get_rotation_quaternion().angle_to(sk.get_bone_pose_rotation(arm)), 0.0, 0.001)
		_sample(player, &"run", animator._loco_elapsed / animator._anim_player.get_animation(&"run").length)
		assert_almost_eq(layered_leg.basis.get_rotation_quaternion().angle_to(sk.get_bone_pose_rotation(leg)), 0.0, 0.001)
		# T-133: the stride shares the speed with the step rate; together they carry it.
		var three_quarter: float = animator.run_cycle_speed * 0.75
		assert_almost_eq(animator.run_rate_for(three_quarter) * animator.run_stride_for(three_quarter), 0.75, 0.001)


func test_interruptions_leave_no_stuck_deformation() -> void:
	var player: PlayerController = _player()
	var animator: PlayerAnimator = player.animator
	var shape: CollisionShape3D = player.get_node("CollisionShape3D") as CollisionShape3D
	var collision_before: Transform3D = shape.transform
	for clip: StringName in [&"run_launch", &"dash_land"]:
		for action: int in 4:
			if player.is_dashing:
				player._physics_process(player.dash_duration + 0.01)
			player.taijutsu.cancel_all()
			player._set_state(PlayerController.State.MOVE)
			animator.play_run_launch() if clip == &"run_launch" else animator.play_skid_stop()
			animator.tick(0.05)
			match action:
				0: animator.play_locomotion(true)
				1: assert_true(player.trigger_light_attack())
				2:
					player._cooldown_remaining = 0.0
					assert_true(player.start_dash())
				3: animator.play_weave_sign(Sign.RIGHT)
			animator.tick(0.2)
			assert_eq(shape.transform, collision_before)
			assert_eq(animator.model_root.scale, Vector3.ONE)
			var scale_error: float = 0.0
			for bone: int in animator._skeleton.get_bone_count():
				scale_error = maxf(scale_error, animator._skeleton.get_bone_pose_scale(bone).distance_to(Vector3.ONE))
			assert_lt(scale_error, 0.0001, "%s interrupt %d preserves scale" % [clip, action])
