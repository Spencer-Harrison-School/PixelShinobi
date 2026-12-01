extends GutTest

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT: PackedScene = preload("res://actors/enemies/grunt.tscn")
const TICK: float = 1.0 / 60.0

var world: Node3D
var player: PlayerController


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	player = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	player.aim_assist_enabled = false
	player.gravity = 0.0
	player.feedback_profile = player.feedback_profile.duplicate() as CombatFeedbackProfile
	player.feedback_profile.enabled = false
	world.add_child(player)
	player.set_physics_process(false)
	player.weave_input.set_physics_process(false)


func after_each() -> void:
	for action: StringName in [GameInput.WIRE, &"aim_right", &"move_right"]:
		Input.action_release(action)


func _enemy(at: Vector3) -> Grunt:
	var enemy: Grunt = GRUNT.instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	enemy.position = at
	enemy.set_ai_enabled(false)
	world.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func _throw() -> GiantShurikenProjectile:
	player.set_ninja_tool(&"giant_shuriken")
	assert_true(player.trigger_tool_throw())
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	return player._tool_projectiles.back() as GiantShurikenProjectile


func test_wire_bends_with_inertia_and_only_while_held() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	projectile.set_wire_input(false, Vector3.RIGHT)
	projectile.step(0.1)
	assert_eq(projectile.direction, Vector3.FORWARD)
	projectile.set_wire_input(true, Vector3.RIGHT)
	projectile.step(0.1)
	assert_gt(projectile.direction.x, 0.0)
	assert_lt(projectile.direction.x, 0.5, "full stick bends instead of snapping")
	assert_almost_eq(projectile.direction.length(), 1.0, 0.0001)
	assert_almost_eq(projectile.direction.angle_to(Vector3.FORWARD), player.tool_definition.wire_turn_rate * 0.1, 0.001)


func test_reversing_wire_preserves_momentum() -> void:
	var direction: Vector3 = GiantShurikenProjectile.steer_direction(Vector3.FORWARD, Vector3.BACK, 2.0, 0.1)
	assert_lt(direction.angle_to(Vector3.FORWARD), 0.201)
	assert_lt(direction.z, 0.0)


func test_wire_input_leaves_left_stick_movement_and_attack_facing_independent() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	player.taijutsu.advance(player.tool_definition.b_move.total_time())
	player.enable_player_input = true
	Input.action_press(&"aim_right")
	player.step_simulation(TICK, false)
	assert_eq(projectile.direction, Vector3.FORWARD, "bare right stick has no steering effect")
	Input.action_press(GameInput.WIRE)
	Input.action_press(&"move_right")
	player.step_simulation(TICK, false)
	assert_gt(projectile.direction.x, 0.0)
	assert_gt(player.velocity.x, 0.0, "left stick still moves during wire control")
	assert_eq(player.facing, Vector3.RIGHT)
	assert_lt(projectile.direction.x, 0.1, "wire direction remains independent of player facing")
	Input.action_release(GameInput.WIRE)
	player.step_simulation(TICK, false)
	assert_eq(projectile.state, NinjaToolProjectile.State.RETURN)


func test_wire_release_recalls_and_catch_restores_only_one_item() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	projectile.step(0.5)
	assert_eq(player.tool_ammo.available(), 0)
	projectile.set_wire_input(true, Vector3.RIGHT)
	projectile.set_wire_input(false, Vector3.ZERO)
	assert_eq(projectile.state, NinjaToolProjectile.State.RETURN)
	assert_eq(player.tool_ammo.available(), 0, "wire release starts retrieval, not instant ammo")
	projectile.step(0.5)
	assert_eq(player.tool_ammo.available(), 1)
	assert_true(projectile.is_queued_for_deletion())


func test_disabling_live_input_drops_wire_instead_of_retaining_stale_steering() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	projectile.step(0.5)
	player.enable_player_input = true
	Input.action_press(GameInput.WIRE)
	Input.action_press(&"aim_right")
	player._update_tool_wire_input()
	assert_true(projectile._wire_held)
	player.enable_player_input = false
	player._update_tool_wire_input()
	assert_false(projectile._wire_held)
	assert_eq(projectile.state, NinjaToolProjectile.State.RETURN)


func test_unwired_throw_flies_without_auto_recalling_immediately() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	projectile.step(1.0)
	assert_eq(projectile.state, NinjaToolProjectile.State.FLIGHT)
	assert_lt(projectile.global_position.z, -4.0)
	assert_eq(player.tool_ammo.available(), 0)


func test_flight_ends_at_six_seconds_even_with_wire_held() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	projectile.set_wire_input(true, Vector3.ZERO)
	projectile.step(6.0)
	assert_eq(projectile.state, NinjaToolProjectile.State.RETURN)
	projectile.step(projectile.global_position.distance_to(player.global_position) / player.tool_definition.return_speed + 0.1)
	assert_eq(player.tool_ammo.available(), 1)


func test_lost_momentum_returns_before_timeout() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	projectile._speed = player.tool_definition.minimum_flight_speed
	projectile.step(TICK)
	assert_eq(projectile.state, NinjaToolProjectile.State.RETURN)


func test_wall_stop_is_a_pickup_and_release_does_not_recall_it() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = JutsuShape.LAYER_WORLD
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 3, 0.15)
	collision.shape = box
	wall.add_child(collision)
	wall.position = Vector3(0, 1, -1.5)
	world.add_child(wall)
	var hidden: Grunt = _enemy(Vector3(0, 0, -1.95))
	await get_tree().physics_frame
	var projectile: GiantShurikenProjectile = _throw()
	projectile.set_wire_input(true, Vector3.ZERO)
	projectile.step(1.0)
	assert_eq(projectile.state, NinjaToolProjectile.State.FLOOR)
	assert_eq(hidden.health, hidden.definition.max_health, "broad AoE cannot hit through a thin wall")
	projectile.set_wire_input(false, Vector3.ZERO)
	assert_eq(projectile.state, NinjaToolProjectile.State.FLOOR)
	assert_eq(player.tool_ammo.available(), 0)
	player.global_position = projectile.global_position
	projectile.step(TICK)
	assert_eq(player.tool_ammo.available(), 1)


func test_wall_pickup_recharges_if_left_behind() -> void:
	var projectile: GiantShurikenProjectile = _throw()
	projectile.state = NinjaToolProjectile.State.FLOOR
	projectile.global_position = Vector3(4, 1, 0)
	player.tool_ammo.advance(player.tool_definition.recharge_time)
	projectile.step(TICK)
	assert_true(projectile.is_queued_for_deletion())
	assert_eq(player.tool_ammo.available(), 1)


func test_giant_throw_sweeps_every_enemy_in_a_crowd_as_direct_hits() -> void:
	var left: Grunt = _enemy(Vector3(-0.5, 0, -2))
	var right: Grunt = _enemy(Vector3(0.5, 0, -2))
	var behind: Grunt = _enemy(Vector3(0, 0, -4))
	player.chakra_bar.spend(80.0)
	watch_signals(player)
	await get_tree().physics_frame
	var projectile: GiantShurikenProjectile = _throw()
	projectile.step(0.8)
	for enemy: Grunt in [left, right, behind]:
		assert_lt(enemy.health, enemy.definition.max_health)
	assert_signal_emit_count(player, "hit_resolved", 3)
	for index: int in 3:
		var hit: Dictionary = get_signal_parameters(player, "hit_resolved", index)[1]
		assert_eq(Hit.class_of(hit), Hit.HitClass.DIRECT)
		assert_eq(hit[Hit.ATTACK_ID], projectile.attack_id)
	assert_gt(player.chakra_bar.current, 20.0)
	assert_eq(projectile.state, NinjaToolProjectile.State.FLIGHT, "crowd contact never sticks the giant throw")


func test_giant_throw_rehit_interval_and_enhancement_stacks_share_one_attack() -> void:
	var enemy: Grunt = _enemy(Vector3(0, 0, -2))
	player.chakra_word.activate(player.chakra_word_library[2], preload("res://data/natures/lightning.tres"), false)
	await get_tree().physics_frame
	var projectile: GiantShurikenProjectile = _throw()
	projectile.definition = projectile.definition.duplicate() as NinjaToolDef
	projectile.definition.flight_drag = 0.0
	projectile.definition.minimum_flight_speed = 0.0
	projectile.global_position = enemy.global_position + Vector3.UP * 0.9
	projectile._speed = 0.01
	projectile.step(TICK)
	var health: float = enemy.health
	assert_eq(enemy.stacks.count, 1)
	projectile.step(0.1)
	assert_eq(enemy.health, health)
	enemy.stacks.tick(0.46)
	projectile.step(0.36)
	assert_lt(enemy.health, health)
	assert_eq(enemy.stacks.count, 2)


func test_both_links_hit_wide_or_long_targets() -> void:
	for tool_id: StringName in [&"giant_shuriken", &"sword"]:
		player.set_ninja_tool(tool_id)
		var a: Grunt = _enemy(Vector3(-1.4, 0, -1.0) if tool_id == &"giant_shuriken" else Vector3(0, 0, -2.4))
		var b: Grunt = _enemy(Vector3(1.4, 0, -1.0) if tool_id == &"giant_shuriken" else Vector3(0.4, 0, -2.2))
		await get_tree().physics_frame
		assert_true(player.trigger_tool_link())
		player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
		assert_lt(a.health, a.definition.max_health)
		assert_lt(b.health, b.definition.max_health)
		player.taijutsu.advance(player.tool_definition.link_move.total_time())
		a.queue_free()
		b.queue_free()


func test_spin_invulnerability_and_dash_cancel_follow_phase_boundaries() -> void:
	player.set_ninja_tool(&"sword")
	assert_true(player.trigger_tool_throw())
	assert_false(player.is_invulnerable())
	assert_false(player.start_dash(), "startup cannot be dash-cancelled")
	assert_eq(player.tool_ammo.available(), 1)
	player.taijutsu.advance(player.tool_definition.b_move.startup)
	assert_true(player.is_invulnerable())
	assert_false(player.start_dash(), "nothing cancels the spin")
	assert_eq(player.tool_ammo.available(), 0)
	player.take_hit(Hit.make(20.0))
	assert_eq(player.health, player.max_health)
	assert_false(player.cast_jutsu_slot(0))
	player.taijutsu.advance(player.tool_definition.b_move.active)
	assert_false(player.is_invulnerable())
	assert_true(player.start_dash(), "recovery can be cancelled immediately")
	assert_eq(player.state, PlayerController.State.DASH)


func test_spin_startup_can_be_hit_and_does_not_spend_charge() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_tool_throw()
	player.take_hit(Hit.make(10.0))
	assert_eq(player.health, player.max_health - 10.0)
	assert_eq(player.state, PlayerController.State.HIT_STUN)
	assert_eq(player.tool_ammo.available(), 1)


func test_spin_recovery_can_be_hit() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_tool_throw()
	player.taijutsu.advance(player.tool_definition.b_move.startup + player.tool_definition.b_move.active)
	player.take_hit(Hit.make(10.0))
	assert_eq(player.health, player.max_health - 10.0)
	assert_eq(player.state, PlayerController.State.HIT_STUN)


func test_spin_charge_recharges_on_shared_ammo_clock() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_tool_throw()
	player.taijutsu.advance(player.tool_definition.b_move.total_time() + TICK)
	assert_eq(player.tool_ammo.available(), 0)
	assert_false(player.trigger_tool_throw())
	player.tool_ammo.advance(2.74)
	assert_eq(player.tool_ammo.available(), 0)
	player.tool_ammo.advance(0.01)
	assert_eq(player.tool_ammo.available(), 1)
	assert_true(player.trigger_tool_throw())


func test_buffered_spin_rechecks_charge_before_starting() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_tool_throw()
	assert_false(player.trigger_tool_throw(), "a second startup press buffers")
	player.taijutsu.advance(player.tool_definition.b_move.total_time() + TICK)
	assert_false(player.taijutsu.is_attacking(), "a stale queued B must not start an empty spin")
	assert_false(player.is_invulnerable())
	assert_eq(player.tool_ammo.available(), 0)


func test_spin_hits_circle_over_time_with_rehit_gate_and_direct_class() -> void:
	player.set_ninja_tool(&"sword")
	var front: Grunt = _enemy(Vector3(0, 0, -1.1))
	var back: Grunt = _enemy(Vector3(0, 0, 1.1))
	var side: Grunt = _enemy(Vector3(1.1, 0, 0))
	var far: Grunt = _enemy(Vector3(2.5, 0, 2.5))
	player.chakra_bar.spend(80.0)
	watch_signals(player)
	await get_tree().physics_frame
	player.trigger_tool_throw()
	player.taijutsu.advance(player.tool_definition.b_move.startup)
	for enemy: Grunt in [front, back, side]:
		assert_eq(enemy.health, enemy.definition.max_health - player.tool_definition.b_move.damage)
	assert_eq(far.health, far.definition.max_health)
	player._swing_hits.advance(0.1)
	player._check_melee_hits()
	assert_signal_emit_count(player, "hit_resolved", 3)
	player._swing_hits.advance(0.11)
	player._check_melee_hits()
	assert_signal_emit_count(player, "hit_resolved", 6)
	var first_hit: Dictionary = get_signal_parameters(player, "hit_resolved", 0)[1]
	var last_hit: Dictionary = get_signal_parameters(player, "hit_resolved", 5)[1]
	assert_eq(Hit.class_of(last_hit), Hit.HitClass.DIRECT)
	assert_eq(first_hit[Hit.ATTACK_ID], last_hit[Hit.ATTACK_ID])
	assert_gt(player.chakra_bar.current, 20.0)


func test_spin_travels_half_current_dash_distance_and_only_during_spin() -> void:
	player.set_ninja_tool(&"sword")
	player.dash_distance = 6.0
	player.trigger_tool_throw()
	for index: int in 8:
		await get_tree().physics_frame
		player.step_simulation(TICK, false)
	assert_lt(player.position.length(), 0.01, "startup stays planted")
	for index: int in 54:
		await get_tree().physics_frame
		player.step_simulation(TICK, false)
	assert_almost_eq(player.position.z, -3.0, 0.04)
	assert_almost_eq(player.position.x, 0.0, 0.001)


func test_spin_distance_survives_completing_all_phases_in_one_accelerated_tick() -> void:
	player.set_ninja_tool(&"sword")
	player.dash_distance = 6.0
	# T-090 caps the attack playback rate (2.2x); lift the cap here so the whole spin still fits
	# in one tick, the edge case this test covers. (Bypasses the export's 4.0 range on purpose.)
	player.animator.set(&"max_attack_playback_rate", 100.0)
	player.set_attack_speed_multiplier(100.0)
	player.trigger_tool_throw()
	await get_tree().physics_frame
	player.step_simulation(TICK, false)
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_almost_eq(player.position.z, -3.0, 0.04)
	for index: int in 3:
		await get_tree().physics_frame
		player.step_simulation(TICK, false)
	assert_almost_eq(player.position.z, -3.0, 0.04, "finishing the spin leaves no residual travel velocity")


func test_accelerated_buffered_redirect_keeps_spin_distance_in_its_committed_direction() -> void:
	player.set_ninja_tool(&"sword")
	player.dash_distance = 6.0
	player.trigger_tool_throw()
	player.taijutsu.advance(0.72)
	player.facing = Vector3.RIGHT
	player.trigger_light_attack()
	player.set_attack_speed_multiplier(6.0)
	await get_tree().physics_frame
	# 0.1 s of attack time in one tick, whatever T-090's playback-rate cap allows.
	player.step_simulation(6.0 * TICK / player.effective_attack_playback_rate(), false)
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[0])
	assert_almost_eq(player._attack_travel.z, -0.1, 0.002, "spin tail keeps its scaled forward displacement")
	assert_almost_eq(player._attack_travel.x, player.taijutsu.current_move.travel_at(0.02), 0.002, "the follow-up alone redirects right")
