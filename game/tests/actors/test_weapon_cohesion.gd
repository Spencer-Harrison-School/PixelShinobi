extends GutTest

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT: PackedScene = preload("res://actors/enemies/grunt.tscn")
var world: Node3D
var player: PlayerController


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	player = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	world.add_child(player)
	player.set_physics_process(false)
	player.aim_assist_enabled = false
	player.facing = Vector3.FORWARD


func after_each() -> void:
	Input.action_release(GameInput.TOOL_LINK)


func _enemy(at: Vector3) -> Grunt:
	var enemy: Grunt = GRUNT.instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	world.add_child(enemy)
	enemy.global_position = at
	enemy.set_ai_enabled(false)
	enemy.set_physics_process(false)
	return enemy


func _throw_at(enemy: Grunt) -> NinjaToolProjectile:
	assert_true(player.trigger_tool_throw())
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	var projectile: NinjaToolProjectile = player._tool_projectiles.back()
	projectile.global_position = enemy.global_position + Vector3.UP
	projectile.stick_in(enemy)
	player.taijutsu.advance(player.tool_definition.b_move.total_time())
	return projectile


func test_kunai_y_pulls_all_distinct_hosts_and_wire_stays_pinned() -> void:
	var a: Grunt = _enemy(Vector3(-2, 0, -4))
	var b: Grunt = _enemy(Vector3(2, 0, -4))
	var first: NinjaToolProjectile = _throw_at(a)
	_throw_at(b)
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_eq(first.kunai_wire().start_target, mount.palm(&"Hand_L"))
	await get_tree().physics_frame
	assert_true(player.trigger_tool_link())
	player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
	for enemy: Grunt in [a, b]:
		var flat: Vector3 = enemy.global_position - player.global_position
		flat.y = 0.0
		assert_almost_eq(flat.length(), player.tool_definition.kunai_pull_melee_distance, 0.05)


func test_kunai_pull_cannot_cross_a_wall() -> void:
	var enemy: Grunt = _enemy(Vector3(0, 0, -5))
	_throw_at(enemy)
	var wall := StaticBody3D.new()
	wall.collision_layer = JutsuShape.LAYER_WORLD
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5, 3, 0.3)
	collision.shape = box
	wall.add_child(collision)
	wall.position = Vector3(0, 1, -3)
	world.add_child(wall)
	await get_tree().physics_frame
	player.trigger_tool_link()
	player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
	assert_lt(enemy.global_position.z, -3.15, "the enemy body stops behind the wall")


func test_fan_spends_available_ammo_once_and_centers_partial_fans() -> void:
	player.set_ninja_tool(&"shuriken")
	for index: int in 6:
		player.tool_ammo.spend()
	assert_true(player.trigger_tool_link())
	assert_eq(player.tool_ammo.available(), 2, "startup spends nothing")
	player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
	assert_eq(player.tool_ammo.available(), 0)
	assert_eq(player._tool_projectiles.size(), 2)
	var a: NinjaToolProjectile = player._tool_projectiles[0]
	var b: NinjaToolProjectile = player._tool_projectiles[1]
	assert_almost_eq(a.direction.x, -b.direction.x, 0.001)
	assert_almost_eq(a.direction.z, b.direction.z, 0.001)
	assert_not_null(a.find_child("shuriken", false, false))
	assert_not_null(b.find_child("shuriken", false, false))
	assert_ne(a.token, b.token)
	player.taijutsu.advance(1.0)
	assert_false(player.trigger_tool_link(), "empty Y does not start or buffer")
	player.tool_ammo.advance(player.tool_definition.recharge_time)
	assert_eq(player.tool_ammo.available(), 8)


func test_full_fan_launches_six_and_has_no_melee_damage() -> void:
	player.set_ninja_tool(&"shuriken")
	var enemy: Grunt = _enemy(Vector3(0, 0, -0.8))
	await get_tree().physics_frame
	player.trigger_tool_link()
	player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
	assert_eq(player._tool_projectiles.size(), 6)
	assert_eq(player.tool_ammo.available(), 2)
	assert_eq(enemy.health, enemy.definition.max_health, "damage waits for projectile contacts")


func test_sword_combo_advances_on_execution_preserves_light_chain_and_draws_both_blades() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_light_attack()
	player.taijutsu.advance(1.0)
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	for index: int in 4:
		assert_true(player.trigger_tool_link())
		assert_eq(player.taijutsu.current_move, player.tool_definition.link_combo[index % 3])
		assert_true(mount.is_drawn(&"jian") and mount.is_drawn(&"ninjato"))
		player.taijutsu.advance(player.taijutsu.current_move.total_time() + 0.001)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[1])


func test_sword_buffer_does_not_skip_a_combo_step_and_idle_resets_it() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_tool_link()
	assert_false(player.trigger_tool_link())
	assert_false(player.trigger_tool_link())
	var move: TaijutsuMove = player.taijutsu.current_move
	# Buffer close enough to recovery that it survives the real-time input window.
	player.taijutsu.advance(move.startup + move.active)
	player.trigger_tool_link()
	player.taijutsu.advance(move.transition_time + 0.001)
	assert_eq(player.taijutsu.current_move, player.tool_definition.link_combo[1])
	player.taijutsu.advance(1.0)
	player.step_simulation(1.0, false)
	player.trigger_tool_link()
	assert_eq(player.taijutsu.current_move, player.tool_definition.link_combo[0])


func test_giant_hold_survives_large_ticks_and_release_ends_damage() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	player.trigger_tool_link()
	player.taijutsu.held_tool_move = player.tool_definition.link_move
	player.taijutsu.hold_tool_active = true
	player.taijutsu.held_duration_limit = player.tool_definition.link_hold_max_duration
	player.taijutsu.advance(1.5)
	assert_true(player.taijutsu.is_active())
	assert_gt(player.taijutsu.held_elapsed, 1.0)
	assert_eq(player.tool_ammo.available(), 1, "held melee does not spend thrown ammo")
	player.taijutsu.hold_tool_active = false
	player.taijutsu.advance(0.001)
	assert_eq(player.taijutsu.phase, TaijutsuRouter.Phase.RECOVERY)
	assert_gte(player.taijutsu.move_elapsed, player.tool_definition.link_move.startup + player.tool_definition.link_move.active)
	assert_false(player.taijutsu.is_active())
	assert_true(player.start_dash(), "dash cancels release recovery")


func test_giant_hold_caps_at_two_actor_seconds_at_any_attack_speed() -> void:
	for rate: float in [1.0, 2.2]:
		player.set_ninja_tool(&"giant_shuriken")
		player.taijutsu.cancel_all()
		player._set_state(PlayerController.State.MOVE)
		player.trigger_tool_link()
		player.taijutsu.held_tool_move = player.tool_definition.link_move
		player.taijutsu.held_duration_limit = player.tool_definition.link_hold_max_duration
		player.taijutsu.hold_tool_active = true
		player.taijutsu.advance(player.tool_definition.link_move.startup)
		player.taijutsu.advance(1.99 * rate, 1.99)
		assert_true(player.taijutsu.is_active())
		player.taijutsu.advance(0.01 * rate, 0.01)
		assert_eq(player.taijutsu.phase, TaijutsuRouter.Phase.RECOVERY)
		assert_almost_eq(player.taijutsu._held_time, 2.0, 0.00001)
		player.taijutsu.advance(5.0)
		assert_false(player.taijutsu.is_attacking(), "holding the same press never repeats the attack")


func test_continuous_y_times_out_and_new_press_can_start_another_hold() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	player.enable_player_input = true
	Input.action_press(GameInput.TOOL_LINK)
	player.trigger_tool_link()
	player.step_simulation(3.0, false)
	assert_false(player.taijutsu.is_attacking())
	player.step_simulation(1.0, false)
	assert_false(player.taijutsu.is_attacking())
	Input.action_release(GameInput.TOOL_LINK)
	Input.action_press(GameInput.TOOL_LINK)
	assert_true(player.trigger_tool_link())
	player.step_simulation(player.tool_definition.link_move.startup + 0.1, false)
	assert_true(player.taijutsu.is_active(), "a fresh press starts a new hold")


func test_giant_release_during_startup_never_delivers_a_late_contact() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	player.trigger_tool_link()
	player.taijutsu.held_tool_move = player.tool_definition.link_move
	player.taijutsu.hold_tool_active = true
	player.taijutsu.advance(0.05)
	watch_signals(player.taijutsu)
	player.taijutsu.hold_tool_active = false
	player.taijutsu.advance(0.01)
	assert_eq(player.taijutsu.phase, TaijutsuRouter.Phase.RECOVERY)
	assert_signal_not_emitted(player.taijutsu, "active_started")


func test_held_attack_expires_old_buffers_and_dash_cancels_active() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	player.trigger_tool_link()
	player.taijutsu.held_tool_move = player.tool_definition.link_move
	player.taijutsu.hold_tool_active = true
	player.taijutsu.advance(0.3)
	player.trigger_light_attack()
	player.taijutsu.advance(2.0, 1.0)
	assert_false(player.taijutsu.has_buffered_input())
	assert_true(player.start_dash())
	assert_false(player.taijutsu.is_attacking())


func test_buffered_held_attack_stays_active_when_large_tick_crosses_follow_up() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	player.trigger_light_attack()
	var light: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(light.startup + light.active)
	player.trigger_tool_link()
	player.taijutsu.held_tool_move = player.tool_definition.link_move
	player.taijutsu.hold_tool_active = true
	player.taijutsu.advance(3.0)
	assert_eq(player.taijutsu.current_move, player.tool_definition.link_move)
	assert_true(player.taijutsu.is_active())


func test_tool_router_reports_total_travel_across_all_phases() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_tool_link()
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.total_time() + 0.1)
	assert_almost_eq(player.taijutsu.travel_delta, move.lunge, 0.0001)


func test_sword_trails_sample_both_real_blade_tips_and_clear_on_cancel() -> void:
	player.set_ninja_tool(&"sword")
	player.trigger_tool_link()
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.startup + 0.001)
	for index: int in 3:
		player.animator.sync_move(move, move.startup + float(index) * move.active * 0.3, 0.016)
		await get_tree().process_frame
		player._update_blade_trails(0.016)
	assert_eq(player._blade_trails.size(), 2)
	for trail: BladeSlashTrail in player._blade_trails:
		assert_gt(trail.mesh.get_surface_count(), 0)
	player.start_dash()
	for trail: BladeSlashTrail in player._blade_trails:
		assert_eq(trail.mesh.get_surface_count(), 0)
