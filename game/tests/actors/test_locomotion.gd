extends GutTest
## T-059: the Ronin's ninja run (art/characters/ronin_shinobi/locomotion.py), measured in the GLB.
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const FPS: float = 60.0


func _player() -> PlayerController:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	return player


## Skeleton-space origins of the named bones at every frame of the clip (forward is +Z).
func _sample(player: PlayerController, clip: StringName, bones: Array[String]) -> Array[Dictionary]:
	var ap: AnimationPlayer = player.animator._anim_player
	var skeleton: Skeleton3D = player.animator._skeleton
	ap.play(clip)
	var frames: int = roundi(ap.get_animation(clip).length * FPS)
	var out: Array[Dictionary] = []
	for frame: int in frames + 1:
		ap.seek(float(frame) / FPS, true)
		var row: Dictionary = {"time": float(frame) / FPS}
		for bone: String in bones:
			row[bone] = skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
		out.append(row)
	return out


func test_ninja_run_plants_feet_without_sliding() -> void:
	var player: PlayerController = _player()
	var ap: AnimationPlayer = player.animator._anim_player
	assert_true(ap.has_animation(&"run"))
	var anim: Animation = ap.get_animation(&"run")
	assert_eq(anim.loop_mode, Animation.LOOP_LINEAR, "The run loops")
	var speed: float = player.animator.run_cycle_speed
	assert_almost_eq(speed, player.move_speed, 0.001, "The run is planted for the player's run speed")
	var rows: Array[Dictionary] = _sample(player, &"run", ["Toe_L", "Toe_R"] as Array[String])
	var ground: float = INF
	for row: Dictionary in rows:
		ground = minf(ground, minf((row["Toe_L"] as Vector3).y, (row["Toe_R"] as Vector3).y))
	var flight: int = 0
	for side: String in ["Toe_L", "Toe_R"]:
		var stances: int = 0
		var anchor: float = NAN
		var spread: float = 0.0
		var lowest: float = INF
		var highest: float = -INF
		var was_planted: bool = false
		var gap: int = 99
		for i: int in rows.size() - 1:
			var ball: Vector3 = rows[i][side]
			# Planted: within 1.2 cm of the floor (the IK leg isn't perfectly planar, so the ball
			# wobbles a few mm). A one-frame lift inside a stance doesn't start a new stance.
			var planted: bool = ball.y < ground + 0.012
			if planted and not was_planted and gap <= 1:
				was_planted = true
			gap = 0 if planted else gap + 1
			if planted:
				# While planted the ball moves backward at the run speed, so it's fixed in the world.
				var world_z: float = ball.z + speed * float(rows[i]["time"])
				if not was_planted:
					stances += 1
					lowest = world_z
					highest = world_z
				lowest = minf(lowest, world_z)
				highest = maxf(highest, world_z)
				spread = maxf(spread, highest - lowest)
			was_planted = planted
		# A stance that runs over the loop end is counted twice; one or two runs means one stance.
		assert_between(stances, 1, 2, "%s lands once per cycle" % side)
		assert_lt(spread, 0.02, "%s slides %.1f cm while planted (1 px is about 5 cm)" % [side, spread * 100.0])
	for i: int in rows.size() - 1:
		if (rows[i]["Toe_L"] as Vector3).y > ground + 0.012 and (rows[i]["Toe_R"] as Vector3).y > ground + 0.012:
			flight += 1
	assert_gt(flight, (rows.size() - 1) / 4, "Both feet leave the floor between steps (a run, not a walk)")


func test_ninja_run_leans_in_with_the_arms_swept_back() -> void:
	var player: PlayerController = _player()
	var rows: Array[Dictionary] = _sample(player, &"run",
		["Hips", "Neck", "Hand_L", "Hand_R", "Chest"] as Array[String])
	var low: float = INF
	var high: float = -INF
	for row: Dictionary in rows:
		var torso: Vector3 = (row["Neck"] as Vector3) - (row["Hips"] as Vector3)
		var lean: float = rad_to_deg(atan2(torso.z, torso.y))
		assert_gt(lean, 28.0, "Torso leans well forward from the hips (%.0f deg)" % lean)
		low = minf(low, (row["Hips"] as Vector3).y)
		high = maxf(high, (row["Hips"] as Vector3).y)
		for hand: String in ["Hand_L", "Hand_R"]:
			assert_lt((row[hand] as Vector3).z, (row["Chest"] as Vector3).z, "%s trails behind the chest" % hand)
	# Human, 2026-11-29: the deep step-down read as hopping. The pelvis stays nearly level.
	assert_lt(high - low, 0.08, "Pelvis rises and falls %.1f cm: it should glide, not hop" % ((high - low) * 100.0))
	var first: Dictionary = rows[0]
	var last: Dictionary = rows[rows.size() - 1]
	for bone: String in ["Hips", "Neck", "Hand_L", "Hand_R"]:
		assert_almost_eq((first[bone] as Vector3).distance_to(last[bone] as Vector3), 0.0, 0.01,
			"%s returns to its start: the loop is seamless" % bone)


func test_run_playback_rate_follows_ground_speed() -> void:
	var player: PlayerController = _player()
	var animator: PlayerAnimator = player.animator
	assert_almost_eq(animator.run_rate_for(animator.run_cycle_speed), 1.0, 0.0001)
	assert_almost_eq(animator.run_rate_for(animator.run_cycle_speed * 0.75), 0.75, 0.0001)
	assert_almost_eq(animator.run_rate_for(0.2), animator.run_rate_range.x, 0.0001, "Slow tilts don't crawl")
	animator.play_locomotion(true)
	animator.set_locomotion_speed(animator.run_cycle_speed * 0.75)
	assert_almost_eq(animator._anim_player.speed_scale, 0.75, 0.0001)
	animator.play_locomotion(false)
	assert_almost_eq(animator._anim_player.speed_scale, 1.0, 0.0001, "Idle plays at its own rate")
	animator.set_locomotion_speed(1.0)
	assert_almost_eq(animator._anim_player.speed_scale, 1.0, 0.0001, "Only the run is rate-matched")
