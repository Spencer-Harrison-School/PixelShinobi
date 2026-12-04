extends GutTest

var player: PlayerController


func before_each() -> void:
	player = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_physics_process(false)
	player.set_ninja_tool(&"sword")


func _bone(move: TaijutsuMove, seconds: float, name: StringName) -> Transform3D:
	player.animator.play_move(move)
	player.animator.sync_move(move, seconds, 0.0)
	var skeleton: Skeleton3D = player.animator._skeleton
	return skeleton.get_bone_global_pose(skeleton.find_bone(name))


func test_buffered_sword_handoffs_keep_hands_and_feet_connected() -> void:
	var moves: Array[TaijutsuMove] = player.tool_definition.link_combo
	for index: int in range(moves.size()):
		var move: TaijutsuMove = moves[index]
		var next: TaijutsuMove = moves[(index + 1) % moves.size()]
		var boundary: float = move.startup + move.active + move.transition_time
		for bone: StringName in [&"Hand_L", &"Hand_R", &"Foot_L", &"Foot_R", &"Hips", &"Chest"]:
			var outgoing: Transform3D = _bone(move, boundary, bone)
			var incoming: Transform3D = _bone(next, 0.0, bone)
			assert_lt(outgoing.origin.distance_to(incoming.origin), 0.05, "%s -> %s %s position handoff" % [move.id, next.id, bone])
			assert_lt(outgoing.basis.get_rotation_quaternion().angle_to(incoming.basis.get_rotation_quaternion()), 0.15, "%s -> %s %s orientation handoff" % [move.id, next.id, bone])


func test_sword_step_plants_support_foot_and_lead_foot_at_contact() -> void:
	for move: TaijutsuMove in player.tool_definition.link_combo:
		for side: StringName in [&"Foot_R", &"Foot_L"]:
			var start: float = 0.0 if side == &"Foot_R" else move.startup
			var finish: float = move.startup if side == &"Foot_R" else move.startup + move.active + move.transition_time
			var anchor: Vector3 = _bone(move, start, side).origin + Vector3.BACK * move.travel_at(start)
			var maximum: float = 0.0
			for sample: int in range(13):
				var seconds: float = lerpf(start, finish, float(sample) / 12.0)
				var point: Vector3 = _bone(move, seconds, side).origin + Vector3.BACK * move.travel_at(seconds)
				maximum = maxf(maximum, point.distance_to(anchor))
			assert_lt(maximum, 0.05, "%s %s support slide %.2f cm" % [move.id, side, maximum * 100.0])
		assert_almost_eq(move.travel_at(move.total_time()), 0.3, 0.001)
		assert_almost_eq(move.travel_at(move.startup), 0.27, 0.005)


func test_chain_timing_damage_and_defensive_cancels_are_preserved() -> void:
	for index: int in range(3):
		var move: TaijutsuMove = player.tool_definition.link_combo[index]
		assert_eq(move.startup, 0.2)
		assert_eq(move.active, 0.14)
		assert_eq(move.recovery, 0.4 if index == 2 else 0.34)
		assert_eq(move.damage, 16.0 if index == 2 else 12.0)
	assert_true(player.trigger_tool_link())
	player.taijutsu.advance(0.25)
	assert_true(player.start_dash())
	assert_eq(player.state, PlayerController.State.DASH)
	assert_false(player.taijutsu.is_attacking())


func test_reauthored_chain_hits_through_normal_player_simulation() -> void:
	var floor_body := StaticBody3D.new()
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(20, 0.2, 20)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	floor_body.position.y = -0.1
	add_child_autofree(floor_body)
	var enemy := (load("res://actors/enemies/sparring_partner.tscn") as PackedScene).instantiate() as SparringPartner
	enemy.definition = (load("res://data/enemies/grunt.tres") as EnemyDef).duplicate() as EnemyDef
	enemy.definition.max_health = 100.0
	add_child_autofree(enemy)
	enemy.global_position = Vector3(0, 0, -2)
	enemy.set_physics_process(false)
	enemy.set_ai_enabled(false)
	await wait_physics_frames(2)
	player.facing = Vector3.FORWARD
	player.aim_assist_enabled = false
	assert_true(player.trigger_tool_link())
	var queued: Dictionary = {}
	for frame: int in range(132):
		await get_tree().physics_frame
		var move: TaijutsuMove = player.taijutsu.current_move
		if move != null and move != player.tool_definition.link_combo[2] and player.taijutsu.phase == TaijutsuRouter.Phase.ACTIVE and not queued.has(move.id):
			player.trigger_tool_link()
			queued[move.id] = true
		player.step_simulation(1.0 / 60.0, false)
		enemy._physics_process(1.0 / 60.0)
	assert_almost_eq(enemy.health, 60.0, 0.01, "All three authored cuts connect once for 12 + 12 + 16 damage")
	assert_eq(player._tool_combo_position, 0)
