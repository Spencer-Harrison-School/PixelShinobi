extends GutTest
## T-078: the dash (burst + lunge) and its landing (art/characters/ronin_shinobi/dash.py), in
## the GLB, and the hand-over between them that must never hold up control.
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const FPS: float = 60.0


func _player() -> PlayerController:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	return player


func _sample(player: PlayerController, clip: StringName, bones: Array[String]) -> Array[Dictionary]:
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	ap.play(clip)
	var frames: int = roundi(ap.get_animation(clip).length * FPS)
	var out: Array[Dictionary] = []
	for frame: int in frames + 1:
		ap.seek(float(frame) / FPS, true)
		var row: Dictionary = {}
		for bone: String in bones:
			row[bone] = skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
		out.append(row)
	return out


func _finish_dash(player: PlayerController) -> void:
	assert_true(player.start_dash())
	player._physics_process(player.dash_duration + 0.001)


func test_lunge_is_low_long_and_leans_in() -> void:
	var player: PlayerController = _player()
	var idle_hips: float = (_sample(player, &"idle", ["Hips"] as Array[String])[0]["Hips"] as Vector3).y
	var rows: Array[Dictionary] = _sample(player, &"dash",
		["Hips", "Neck", "Toe_L", "Toe_R", "Hand_L", "Hand_R", "Chest"] as Array[String])
	# The held lunge (the middle of the clip): one strong pose.
	var mid: Dictionary = rows[rows.size() / 2]
	var hips: Vector3 = mid["Hips"]
	assert_lt(hips.y, idle_hips - 0.15, "The lunge is low: hips drop %.0f cm" % ((idle_hips - hips.y) * 100.0))
	var stride: float = (mid["Toe_R"] as Vector3).z - (mid["Toe_L"] as Vector3).z
	assert_gt(stride, 1.3, "Front foot far ahead, back foot far behind (%.2f m)" % stride)
	var torso: Vector3 = (mid["Neck"] as Vector3) - hips
	assert_gt(rad_to_deg(atan2(torso.z, torso.y)), 40.0, "The torso pitches hard forward")
	for hand: String in ["Hand_L", "Hand_R"]:
		assert_lt((mid[hand] as Vector3).z, (mid["Chest"] as Vector3).z, "%s sweeps back like the run" % hand)


func test_dash_ends_on_the_run_entry_pose() -> void:
	var player: PlayerController = _player()
	var bones: Array[String] = ["Hips", "Toe_L", "Toe_R", "Hand_L", "Hand_R"] as Array[String]
	var dash_rows: Array[Dictionary] = _sample(player, &"dash", bones)
	var run_rows: Array[Dictionary] = _sample(player, &"run", bones)
	var entry: Dictionary = run_rows[roundi((run_rows.size() - 1) * player.animator.dash_run_entry_phase)]
	var last: Dictionary = dash_rows[dash_rows.size() - 1]
	for bone: String in bones:
		assert_lt((last[bone] as Vector3).distance_to(entry[bone] as Vector3), 0.06,
			"%s: the dash hands over to the run without a pop" % bone)


func test_skid_stop_braces_the_lead_leg_and_pins_the_feet() -> void:
	var player: PlayerController = _player()
	var rows: Array[Dictionary] = _sample(player, &"dash_land", ["Toe_L", "Toe_R", "Hips", "Neck", "Foot_R"] as Array[String])
	# The lead foot lands heel first with the toes up, so each foot is "down" near its own lowest.
	for side: String in ["Toe_L", "Toe_R"]:
		var ground: float = INF
		for row: Dictionary in rows:
			ground = minf(ground, (row[side] as Vector3).y)
		var anchor: Vector3 = Vector3.INF
		var spread: float = 0.0
		var planted_frames: int = 0
		for row: Dictionary in rows:
			var ball: Vector3 = row[side]
			if ball.y < ground + 0.005:
				planted_frames += 1
				if anchor == Vector3.INF:
					anchor = ball
				spread = maxf(spread, Vector2(ball.x - anchor.x, ball.z - anchor.z).length())
			else:
				anchor = Vector3.INF
		assert_gt(planted_frames, 3, "%s lands and holds" % side)
		# The game slides the body; the feet skid with it, so they hold still in skeleton space.
		assert_lt(spread, 0.02, "%s shifts %.1f cm while down" % [side, spread * 100.0])
	var idle_hips: float = (_sample(player, &"idle", ["Hips"] as Array[String])[0]["Hips"] as Vector3).y
	var skid: Dictionary = rows[roundi((rows.size() - 1) * 0.4)]
	var torso: Vector3 = (skid["Neck"] as Vector3) - (skid["Hips"] as Vector3)
	assert_lt(rad_to_deg(atan2(torso.z, torso.y)), 0.0, "At the skid the torso is thrown back against the stop")
	var lead: Vector3 = (skid["Foot_R"] as Vector3) - (skid["Hips"] as Vector3)
	assert_gt(rad_to_deg(atan2(lead.z, -lead.y)), 30.0, "The lead leg is angled well forward, braking")
	var last: Dictionary = rows[rows.size() - 1]
	assert_lt((last["Hips"] as Vector3).y, idle_hips - 0.2, "It ends in a low braced crouch, not standing")


func test_dash_lands_standing_without_holding_control() -> void:
	var player: PlayerController = _player()
	_finish_dash(player)
	assert_eq(player.state, PlayerController.State.MOVE, "The dash ends on time; the landing is visual only")
	assert_eq(player.animator.current_animation_name(), &"dash_land")
	assert_true(player.animator.is_landing())
	# Standing still keeps the landing; it ends in idle on its own.
	player.animator.play_locomotion(false)
	assert_eq(player.animator.current_animation_name(), &"dash_land")
	var length: float = player.animator._anim_player.get_animation(&"dash_land").length
	player.animator.tick(length + 0.01)
	player.animator.play_locomotion(false)
	assert_eq(player.animator.current_animation_name(), &"idle")


func test_any_input_interrupts_the_landing() -> void:
	var player: PlayerController = _player()
	_finish_dash(player)
	player.animator.play_locomotion(true)
	assert_eq(player.animator.current_animation_name(), &"run", "Moving takes over at once")

	_finish_dash_after_cooldown(player)
	assert_true(player.trigger_light_attack(), "An attack starts on the landing's first frame")
	assert_eq(player.state, PlayerController.State.ATTACK)

	_finish_dash_after_cooldown(player)
	player._cooldown_remaining = 0.0
	assert_true(player.start_dash(), "A dash cancels the landing")
	assert_eq(player.animator.current_animation_name(), &"dash")


func _finish_dash_after_cooldown(player: PlayerController) -> void:
	player.taijutsu.cancel_all()
	player._set_state(PlayerController.State.MOVE)
	player._cooldown_remaining = 0.0
	_finish_dash(player)
	assert_eq(player.animator.current_animation_name(), &"dash_land")


func test_moving_dash_exit_enters_the_run_at_its_reach_beat() -> void:
	var player: PlayerController = _player()
	var animator: PlayerAnimator = player.animator
	animator.play_dash(player.dash_duration)
	animator.play_dash_exit(true)
	assert_eq(animator.current_animation_name(), &"run")
	var run_len: float = animator._anim_player.get_animation(&"run").length
	assert_almost_eq(animator._anim_player.current_animation_position, run_len * animator.dash_run_entry_phase, 0.02)
	assert_false(animator.is_landing())


func test_standing_dash_skids_on_then_stops() -> void:
	var player: PlayerController = _player()
	player.facing = Vector3.RIGHT
	var start: Vector3 = player.global_position
	assert_true(player.start_dash())
	var steps: int = 0
	while player.state == PlayerController.State.DASH and steps < 60:
		player._physics_process(1.0 / FPS)
		steps += 1
	# move_and_slide integrates with the engine physics step, which differs in headless runs, so
	# compare distances relative to the dash itself.
	var dash_end: float = player.global_position.x - start.x
	var scale: float = dash_end / player.dash_distance
	assert_true(player.is_sliding())
	for i: int in 30:
		player._physics_process(1.0 / FPS)
	var slide: float = player.global_position.x - start.x - dash_end
	assert_almost_eq(slide / scale, player.dash_slide_distance, 0.15, "Skids %.2f m on to a stop" % (slide / scale))
	assert_false(player.is_sliding())
	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(), 0.0, 0.01, "And stops")


func test_the_skid_never_outlives_another_action() -> void:
	var player: PlayerController = _player()
	_finish_dash(player)
	assert_true(player.is_sliding())
	assert_true(player.trigger_light_attack())
	player._physics_process(1.0 / FPS)
	assert_false(player.is_sliding(), "An attack ends the skid")


func _run_then_release(player: PlayerController, frames: int) -> void:
	player.enable_player_input = true
	Input.action_press(&"move_right")
	for i: int in frames:
		player._physics_process(1.0 / FPS)
	Input.action_release(&"move_right")
	player._physics_process(1.0 / FPS)


func test_letting_go_of_a_full_run_skids_to_a_stop() -> void:
	var player: PlayerController = _player()
	var skids: Array[bool] = []
	player.skid_started.connect(func(from_dash: bool) -> void: skids.append(from_dash))
	_run_then_release(player, 30)
	assert_eq(skids, [false] as Array[bool], "One skid, from the run")
	assert_true(player.is_sliding())
	assert_eq(player.animator.current_animation_name(), &"dash_land", "Same skid stop as the dash")
	assert_gt(player.velocity.x, 0.0, "Still carried forward")
	for i: int in 30:
		player._physics_process(1.0 / FPS)
	assert_false(player.is_sliding())
	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(), 0.0, 0.01, "Then stops")
	player.enable_player_input = false


func test_a_quick_tap_does_not_skid() -> void:
	var player: PlayerController = _player()
	_run_then_release(player, 4)
	assert_false(player.is_sliding(), "A short step stops dead")
	player.enable_player_input = false


func test_the_stick_cancels_a_run_skid() -> void:
	var player: PlayerController = _player()
	_run_then_release(player, 30)
	assert_true(player.is_sliding())
	Input.action_press(&"move_left")
	player._physics_process(1.0 / FPS)
	Input.action_release(&"move_left")
	assert_false(player.is_sliding(), "Turning around takes over at once")
	player.enable_player_input = false


func test_running_from_a_standstill_launches_then_runs() -> void:
	var player: PlayerController = _player()
	var launches: Array[int] = []
	player.run_launched.connect(func() -> void: launches.append(1))
	player.enable_player_input = true
	Input.action_press(&"move_right")
	player._physics_process(1.0 / FPS)
	assert_eq(launches.size(), 1, "One launch")
	assert_eq(player.animator.current_animation_name(), &"run_launch")
	for i: int in 3:
		player._physics_process(1.0 / FPS)
	assert_almost_eq(player.velocity.x, player.move_speed, 0.5, "Movement never waits on the launch")
	var length: float = player.animator._anim_player.get_animation(&"run_launch").length
	for i: int in ceili(length * FPS) + 2:
		player._physics_process(1.0 / FPS)
	assert_eq(player.animator.current_animation_name(), &"run", "Then the run carries on")
	assert_eq(launches.size(), 1, "Only once per start")
	Input.action_release(&"move_right")
	player.enable_player_input = false


func test_dash_with_the_stick_held_does_not_launch() -> void:
	var player: PlayerController = _player()
	var launches: Array[int] = []
	player.run_launched.connect(func() -> void: launches.append(1))
	player.enable_player_input = true
	Input.action_press(&"move_right")
	for i: int in 20:
		player._physics_process(1.0 / FPS)
	launches.clear()
	player._cooldown_remaining = 0.0
	assert_true(player.start_dash())
	for i: int in 20:
		player._physics_process(1.0 / FPS)
	assert_eq(launches.size(), 0, "The dash hands to the run; no launch on top")
	Input.action_release(&"move_right")
	player.enable_player_input = false


func test_launch_ends_on_the_run_drive_beat() -> void:
	var player: PlayerController = _player()
	var bones: Array[String] = ["Hips", "Toe_L", "Toe_R"] as Array[String]
	var rows: Array[Dictionary] = _sample(player, &"run_launch", bones)
	var run_rows: Array[Dictionary] = _sample(player, &"run", bones)
	var entry: Dictionary = run_rows[roundi((run_rows.size() - 1) * player.animator.launch_run_entry_phase)]
	var last: Dictionary = rows[rows.size() - 1]
	for bone: String in bones:
		assert_lt((last[bone] as Vector3).distance_to(entry[bone] as Vector3), 0.06, "%s hands over to the run" % bone)


## An analog stick let go: full tilt, then springing back to centre over a few frames.
func _release_stick(player: PlayerController, tilts: Array[float]) -> void:
	for tilt: float in tilts:
		Input.action_press(&"move_right", tilt)
		player._physics_process(1.0 / FPS)
	Input.action_release(&"move_right")
	player._physics_process(1.0 / FPS)


func test_analog_release_springing_back_still_skids() -> void:
	var player: PlayerController = _player()
	player.enable_player_input = true
	Input.action_press(&"move_right", 1.0)
	for i: int in 30:
		player._physics_process(1.0 / FPS)
	_release_stick(player, [0.7, 0.45, 0.3, 0.22] as Array[float])
	assert_true(player.is_sliding(), "The stick drifting back through half-tilt is a release")
	assert_eq(player.animator.current_animation_name(), &"dash_land")
	player.enable_player_input = false


func test_stick_overshoot_neither_cancels_nor_turns_the_skid() -> void:
	var player: PlayerController = _player()
	player.enable_player_input = true
	Input.action_press(&"move_right", 1.0)
	for i: int in 30:
		player._physics_process(1.0 / FPS)
	Input.action_release(&"move_right")
	player._physics_process(1.0 / FPS)
	assert_true(player.is_sliding())
	# The stick springs past centre: a small reading the other way for a couple of frames.
	Input.action_press(&"move_left", 0.35)
	player._physics_process(1.0 / FPS)
	player._physics_process(1.0 / FPS)
	Input.action_release(&"move_left")
	assert_true(player.is_sliding(), "Overshoot doesn't cancel the skid")
	assert_gt(player.facing.x, 0.9, "And doesn't spin the model round")
	assert_eq(player.animator.current_animation_name(), &"dash_land")
	player.enable_player_input = false


func test_analog_release_at_dash_end_still_skids() -> void:
	var player: PlayerController = _player()
	player.enable_player_input = true
	Input.action_press(&"move_right", 0.25)
	player.facing = Vector3.RIGHT
	assert_true(player.start_dash())
	for i: int in 12:
		player._physics_process(1.0 / FPS)
	Input.action_release(&"move_right")
	assert_true(player.is_sliding() or player.animator.current_animation_name() == &"dash_land",
		"A stick nearly back at centre when the dash ends gets the skid stop")
	player.enable_player_input = false


func test_next_dash_is_ready_0_4_seconds_after_the_last_press() -> void:
	var player: PlayerController = _player()
	assert_true(player.start_dash())
	var step: float = 1.0 / FPS
	var elapsed: float = 0.0
	while elapsed + step < player.dash_cooldown - 0.001:
		player._physics_process(step)
		elapsed += step
		assert_false(player.start_dash(), "Still cooling down at %.2f s" % elapsed)
	player._physics_process(step * 2.0)
	assert_true(player.start_dash(), "Ready again about %.1f s after the first press" % player.dash_cooldown)
	assert_almost_eq(player.dash_cooldown, 0.4, 0.001)
