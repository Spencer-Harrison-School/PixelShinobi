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


func _enemy(at: Vector3 = Vector3(0, 0, -2)) -> Grunt:
	var enemy: Grunt = GRUNT.instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	enemy.set_ai_enabled(false)
	enemy.position = at
	world.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func _projectile() -> NinjaToolProjectile:
	assert_true(player.trigger_tool_throw())
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	for node: Node in world.get_children():
		if node is NinjaToolProjectile:
			node.set_physics_process(false)
			return node as NinjaToolProjectile
	fail_test("Throw did not spawn a projectile")
	return null


func test_throw_spends_at_release_and_dash_before_release_spends_nothing() -> void:
	assert_true(player.trigger_tool_throw())
	assert_eq(player.tool_ammo.available(), 3)
	assert_true(player.start_dash())
	assert_eq(player.tool_ammo.available(), 3)
	assert_eq(world.get_child_count(), 1)


func test_throw_hits_direct_and_feeds_chakra_and_stacks() -> void:
	var enemy: Grunt = _enemy()
	player.chakra_bar.spend(50.0)
	player.chakra_word.activate(player.chakra_word_library[0], player.nature, false)
	watch_signals(player)
	var projectile: NinjaToolProjectile = _projectile()
	var before: float = enemy.health
	projectile.stick_in(enemy)
	assert_lt(enemy.health, before)
	assert_eq(enemy.stacks.count, 1)
	assert_gt(player.chakra_bar.current, 50.0)
	assert_signal_emitted(player, "hit_resolved")
	var parameters: Array = get_signal_parameters(player, "hit_resolved")
	assert_eq(Hit.class_of(parameters[1]), Hit.HitClass.DIRECT)
	assert_true(player.tool_ammo.is_spent(projectile.token), "its own hit must not retrieve the projectile")


func test_another_attackers_hit_returns_stuck_ammo() -> void:
	var enemy: Grunt = _enemy()
	var projectile: NinjaToolProjectile = _projectile()
	projectile.stick_in(enemy)
	enemy.take_hit(Hit.make(1.0, Vector3.ZERO, [], null, Element.Kind.NONE, Vector3.ZERO,
		Hit.HitClass.JUTSU, Hit.next_attack_id()))
	assert_eq(player.tool_ammo.available(), 3)


func test_after_effects_only_return_items_on_a_kill() -> void:
	var enemy: Grunt = _enemy()
	var projectile: NinjaToolProjectile = _projectile()
	projectile.stick_in(enemy)
	enemy.take_hit(Hit.make(1.0, Vector3.ZERO, [], null, Element.Kind.NONE, Vector3.ZERO, Hit.HitClass.AFTER_EFFECT))
	assert_true(player.tool_ammo.is_spent(projectile.token))
	enemy.take_hit(Hit.make(10000.0, Vector3.ZERO, [], null, Element.Kind.NONE, Vector3.ZERO, Hit.HitClass.AFTER_EFFECT))
	assert_eq(player.tool_ammo.available(), 3)


func test_killing_throw_returns_immediately() -> void:
	var enemy: Grunt = _enemy()
	enemy.health = 1.0
	_projectile().stick_in(enemy)
	assert_eq(enemy.state, Grunt.State.DEAD)
	assert_eq(player.tool_ammo.available(), 3)


func test_miss_lands_and_walking_near_it_pulls_and_picks_it_up() -> void:
	var projectile: NinjaToolProjectile = _projectile()
	projectile.step(1.0)
	assert_eq(projectile.state, NinjaToolProjectile.State.FLOOR)
	assert_eq(player.tool_ammo.available(), 2)
	player.global_position = projectile.global_position + Vector3.RIGHT * 0.8
	var before: float = projectile.global_position.x
	projectile.step(0.1)
	assert_gt(projectile.global_position.x, before, "nearby item pulls toward player")
	projectile.step(0.1)
	assert_eq(player.tool_ammo.available(), 3)


func test_x_y_x_and_x_b_x_resume_light_two_for_both_styles() -> void:
	for style_path: String in ["wind_step", "gentle_palm"]:
		for tool_id: StringName in [&"kunai", &"shuriken", &"sword", &"giant_shuriken"]:
			for throw_action: bool in [false, true]:
				player.set_taijutsu_style(load("res://data/taijutsu/%s.tres" % style_path) as TaijutsuStyle)
				player.set_ninja_tool(tool_id)
				player.tool_ammo.advance(player.tool_definition.recharge_time)
				assert_true(player.trigger_light_attack())
				player.taijutsu.advance(player.taijutsu.current_move.total_time() + 0.01)
				assert_true(player.trigger_tool_throw() if throw_action else player.trigger_tool_link())
				assert_eq(player.taijutsu.chain_position, 1)
				player.taijutsu.advance(player.taijutsu.current_move.total_time() + 0.01)
				assert_true(player.trigger_light_attack())
				assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[1])


func test_no_ammo_rejects_throw_without_entering_attack() -> void:
	for index: int in 3:
		player.tool_ammo.spend()
	assert_false(player.trigger_tool_throw())
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_false(player.taijutsu.is_attacking())


func test_swept_throw_hits_enemy_at_high_speed() -> void:
	var enemy: Grunt = _enemy(Vector3(0, 0, -3))
	await get_tree().physics_frame
	var projectile: NinjaToolProjectile = _projectile()
	projectile.step(0.3)
	assert_eq(projectile.state, NinjaToolProjectile.State.STUCK)
	assert_lt(enemy.health, enemy.definition.max_health)


func test_world_obstruction_blocks_an_enemy_behind_it() -> void:
	var enemy: Grunt = _enemy(Vector3(0, 0, -1.95))
	var wall := StaticBody3D.new()
	wall.collision_layer = JutsuShape.LAYER_WORLD
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 3, 0.15)
	collision.shape = box
	wall.add_child(collision)
	wall.position = Vector3(0, 1, -1.5)
	world.add_child(wall)
	await get_tree().physics_frame
	var projectile: NinjaToolProjectile = _projectile()
	projectile.step(0.3)
	assert_eq(projectile.state, NinjaToolProjectile.State.FLOOR)
	assert_eq(enemy.health, enemy.definition.max_health)
	assert_gt(projectile.global_position.z, wall.global_position.z)


func test_throw_commits_left_facing_with_assist_and_ignores_later_turning() -> void:
	_enemy(Vector3(0.5, 0, -2))
	player.facing = Vector3.FORWARD
	assert_true(player.trigger_tool_throw())
	var committed: Vector3 = player._strike_aim
	assert_gt(committed.x, 0.0, "assist adjusts the throw toward the target")
	player.facing = Vector3.RIGHT
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	for node: Node in world.get_children():
		if node is NinjaToolProjectile:
			assert_lt((node as NinjaToolProjectile).direction.distance_to(committed), 0.001)


func test_hud_updates_ammo_when_throwing_recharging_and_switching_tools() -> void:
	var hud := CombatHUD.new()
	world.add_child(hud)
	hud.bind_player(player)
	assert_eq(hud._ammo_label.text, "KUNAI   B: 3 / 3")
	_projectile()
	assert_eq(hud._ammo_label.text, "KUNAI   B: 2 / 3")
	player.tool_ammo.advance(3.5)
	assert_eq(hud._ammo_label.text, "KUNAI   B: 3 / 3")
	player.set_ninja_tool(&"shuriken")
	assert_eq(hud._ammo_label.text, "SHURIKEN   B: 8 / 8")


func test_player_removal_cleans_up_sibling_projectiles() -> void:
	var projectile: NinjaToolProjectile = _projectile()
	world.remove_child(player)
	assert_true(projectile.is_queued_for_deletion())
	assert_eq(player.tool_ammo.available(), 3)
	player.free()


func test_tool_melee_link_is_direct_and_grants_chakra() -> void:
	var enemy: Grunt = _enemy(Vector3(0, 0, -0.9))
	player.chakra_bar.spend(50.0)
	watch_signals(player)
	await get_tree().physics_frame
	assert_true(player.trigger_tool_link())
	player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
	assert_lt(enemy.health, enemy.definition.max_health)
	assert_gt(player.chakra_bar.current, 50.0)
	var parameters: Array = get_signal_parameters(player, "hit_resolved")
	assert_eq(Hit.class_of(parameters[1]), Hit.HitClass.DIRECT)
