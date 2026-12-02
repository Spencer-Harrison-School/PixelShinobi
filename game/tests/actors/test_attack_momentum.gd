extends GutTest

func _player() -> PlayerController:
	var player := preload("res://actors/player/player.tscn").instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_physics_process(false)
	player.weave_input.set_physics_process(false)
	return player


func test_slide_follows_incoming_motion_and_eases_to_zero() -> void:
	var player: PlayerController = _player()
	player.velocity = Vector3(6, 0, 0)
	player.facing = Vector3.FORWARD
	assert_true(player.trigger_light_attack())
	assert_eq(player._attack_slide_initial, Vector3(6, 0, 0))
	var first: Vector3 = player._advance_attack_slide(0.1)
	var second: Vector3 = player._advance_attack_slide(0.1)
	var third: Vector3 = player._advance_attack_slide(0.1)
	assert_gt(first.x, second.x)
	assert_gt(second.x, third.x)
	assert_almost_eq((first + second + third).x, 0.6, 0.0001)
	assert_eq(first.z, 0.0, "Strike aim must not redirect momentum")
	assert_almost_eq(player._attack_slide_velocity().length(), 0.0, 0.0001)


func test_chained_attack_does_not_recapture_authored_lunge() -> void:
	var player: PlayerController = _player()
	player.velocity = Vector3(3, 0, 0)
	assert_true(player.trigger_light_attack())
	player._advance_attack_slide(0.15)
	player.velocity = Vector3(0, 0, -25)
	player._on_taijutsu_move_started(player.taijutsu.current_move)
	assert_eq(player._attack_slide_initial, Vector3(3, 0, 0))
	assert_eq(player._attack_slide_elapsed, 0.15)


func test_stationary_attack_has_no_extra_slide_and_integration_is_step_independent() -> void:
	var player: PlayerController = _player()
	assert_true(player.trigger_light_attack())
	assert_eq(player._advance_attack_slide(1.0), Vector3.ZERO)
	player._attack_slide_initial = Vector3(2, 0, 4)
	player._attack_slide_elapsed = 0.0
	var full: Vector3 = player._advance_attack_slide(0.3)
	player._attack_slide_elapsed = 0.0
	var split: Vector3 = Vector3.ZERO
	for index: int in range(30):
		split += player._advance_attack_slide(0.01)
	assert_almost_eq(split.x, full.x, 0.00001)
	assert_almost_eq(split.z, full.z, 0.00001)


func test_actual_attack_translates_along_momentum_and_dash_cancels() -> void:
	var player: PlayerController = _player()
	player.velocity = Vector3(6, 0, 0)
	player.facing = Vector3.FORWARD
	assert_true(player.trigger_light_attack())
	for index: int in range(6):
		player.step_simulation(1.0 / 60.0, false)
	assert_gt(player.position.x, 0.2, "Attack advances across the floor in prior direction")
	assert_true(player.start_dash())
	player.step_simulation(1.0 / 60.0, false)
	assert_false(player._attack_momentum_live)


func test_lab_reset_before_next_tick_discards_old_momentum() -> void:
	var player: PlayerController = _player()
	player.velocity = Vector3(6, 0, 0)
	assert_true(player.trigger_light_attack())
	player.taijutsu.cancel_all()
	player.state = PlayerController.State.MOVE
	player.velocity = Vector3.ZERO
	assert_true(player.trigger_light_attack())
	assert_eq(player._attack_slide_initial, Vector3.ZERO)


func test_incoming_slide_respects_walls() -> void:
	var player: PlayerController = _player()
	player.collision_mask = 1
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.2, 10, 10)
	collision.shape = shape
	wall.add_child(collision)
	wall.position.x = 0.65
	add_child_autofree(wall)
	await get_tree().physics_frame
	player.velocity = Vector3(6, 0, 0)
	player.facing = Vector3.FORWARD
	assert_true(player.trigger_light_attack())
	for index: int in range(18):
		player.step_simulation(1.0 / 60.0, false)
	assert_lt(player.position.x, 0.4, "Capsule stops before the wall")
