extends GutTest

const TICK: float = 1.0 / 60.0
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const ENEMY: PackedScene = preload("res://actors/enemies/sparring_partner.tscn")
var world: Node3D


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 20))


func after_each() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")


func _box(at: Vector3, size: Vector3, layer: int = 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	world.add_child(body)
	return body


func _actor(enemy: bool = false) -> CharacterBody3D:
	var actor: CharacterBody3D = (ENEMY if enemy else PLAYER).instantiate() as CharacterBody3D
	actor.position = Vector3(-1.5, 0.01, 0)
	if enemy:
		var grunt: Grunt = actor as Grunt
		grunt.definition = preload("res://data/enemies/grunt.tres").duplicate() as EnemyDef
		grunt.definition.move_speed = 6.0
		grunt.definition.attack_range = 0.1
		var target := Node3D.new()
		target.position = Vector3(20, 0, 0)
		world.add_child(target)
		grunt.target = target
	world.add_child(actor)
	actor.set_physics_process(false)
	actor.collision_mask = 1
	if actor is PlayerController:
		(actor as PlayerController).weave_input.set_physics_process(false)
	return actor


func _tick(actor: CharacterBody3D) -> void:
	if actor is PlayerController:
		(actor as PlayerController).step_simulation(TICK, false)
	else:
		(actor as Grunt)._physics_process(TICK)


func test_player_and_enemy_walk_up_and_down_a_low_platform() -> void:
	_box(Vector3(1, 0.1, 0), Vector3(2, 0.2, 4))
	for enemy: bool in [false, true]:
		var actor: CharacterBody3D = _actor(enemy)
		Input.action_press(&"move_right")
		var highest: float = 0.0
		for frame: int in 60:
			await get_tree().physics_frame
			_tick(actor)
			highest = maxf(highest, actor.position.y)
		assert_gt(highest, 0.17, "actor steps onto the 20 cm platform")
		assert_gt(actor.position.x, 3.5, "crosses both platform edges")
		assert_almost_eq(actor.position.y, 0.0, 0.03, "snaps back down to the floor")
		actor.free()


func test_dash_can_mount_a_low_platform() -> void:
	_box(Vector3(1, 0.07, 0), Vector3(2, 0.14, 4))
	var player: PlayerController = _actor() as PlayerController
	player.position.x = -1.0
	player.facing = Vector3.RIGHT
	Input.action_press(&"move_right")
	await get_tree().physics_frame
	assert_true(player.start_dash())
	var highest: float = 0.0
	for frame: int in 10:
		await get_tree().physics_frame
		_tick(player)
		highest = maxf(highest, player.position.y)
	assert_gt(highest, 0.11)
	assert_gt(player.position.x, 2.7)


func test_tall_wall_blocks_both_actors() -> void:
	_box(Vector3(0.5, 0.6, 0), Vector3(1, 1.2, 4))
	for enemy: bool in [false, true]:
		var actor: CharacterBody3D = _actor(enemy)
		Input.action_press(&"move_right")
		for frame: int in 25:
			await get_tree().physics_frame
			_tick(actor)
		assert_lt(actor.position.x, -0.2)
		assert_lt(actor.position.y, 0.1)
		actor.free()


func test_step_requires_headroom() -> void:
	_box(Vector3(1, 0.1, 0), Vector3(2, 0.2, 4))
	_box(Vector3(1, 1.95, 0), Vector3(2, 0.3, 4))
	var player: PlayerController = _actor() as PlayerController
	Input.action_press(&"move_right")
	for frame: int in 25:
		await get_tree().physics_frame
		_tick(player)
	assert_lt(player.position.x, 0.0, "cannot fit between the platform and the ceiling")
	assert_lt(player.position.y, 0.16)


func test_airborne_actor_is_not_teleported_onto_a_step() -> void:
	_box(Vector3(1, 0.1, 0), Vector3(2, 0.2, 4))
	var player: PlayerController = _actor() as PlayerController
	player.position = Vector3(-0.3, 1.0, 0)
	player.velocity = Vector3(6, -1, 0)
	await get_tree().physics_frame
	assert_false(GroundMovement._try_step_up(player, player.movement_profile))
	assert_eq(player.position.y, 1.0)


func test_other_actors_are_not_used_as_stairs() -> void:
	_box(Vector3(1, 0.1, 0), Vector3(2, 0.2, 4), 4)
	var player: PlayerController = _actor() as PlayerController
	player.collision_mask = 5
	player.position = Vector3(-0.37, 0.0, 0)
	player.velocity = Vector3(6, 0, 0)
	await get_tree().physics_frame
	assert_false(GroundMovement._try_step_up(player, player.movement_profile))


func test_enemy_faces_its_movement_and_uses_player_launch_run_and_skid_clips() -> void:
	var enemy: SparringPartner = _actor(true) as SparringPartner
	await get_tree().physics_frame
	_tick(enemy)
	assert_eq(enemy._animator.current_animation_name(), &"run_launch")
	assert_almost_eq(enemy.velocity.x, 2.5, 0.05, "same 150 m/s² acceleration as the player")
	assert_almost_eq(enemy.global_basis.z, Vector3.RIGHT, Vector3.ONE * 0.001)
	for frame: int in 30:
		await get_tree().physics_frame
		_tick(enemy)
	assert_eq(enemy._animator.current_animation_name(), &"run")
	assert_almost_eq(enemy._animator._anim_player.speed_scale, enemy._animator.run_rate_for(6.0), 0.01)
	enemy.set_ai_enabled(false)
	_tick(enemy)
	assert_true(enemy.run_motion.is_sliding())
	assert_eq(enemy._animator.current_animation_name(), &"dash_land")
	for frame: int in 20:
		await get_tree().physics_frame
		_tick(enemy)
	assert_almost_eq(enemy.velocity.x, 0.0, 0.01)
	assert_false(enemy.run_motion.is_sliding())


func test_real_shader_lab_pedestal_can_be_crossed_from_floor_and_back_down() -> void:
	world.get_child(0).free() # The real scene supplies its own floor, below the pedestal.
	var scene: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
	lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	var preview: ShaderLabCombatPreview = lab._combat_preview
	preview.playing = false
	preview.set_physics_process(false)
	preview.target.collision_layer = 0
	var player: PlayerController = preview.player
	player.enable_player_input = true
	player.global_position = Vector3(-3, -0.13, 0)
	Input.action_press(&"move_right")
	var highest: float = -1.0
	for frame: int in 65:
		await get_tree().physics_frame
		_tick(player)
		highest = maxf(highest, player.global_position.y)
	assert_gt(highest, -0.02, "mounts the actual cylinder collision")
	assert_gt(player.global_position.x, 2.7)
	assert_almost_eq(player.global_position.y, -0.14, 0.03)


func test_residual_knockback_keeps_decaying_after_hit_stun_ends() -> void:
	var enemy: Grunt = _actor(true) as Grunt
	enemy.set_ai_enabled(false)
	enemy.take_hit(Hit.make(1.0, Vector3.RIGHT * 20.0))
	var previous: float = 20.0
	for frame: int in 20:
		await get_tree().physics_frame
		_tick(enemy)
		assert_lte(enemy.velocity.x, previous + 0.001, "returning to approach cannot amplify knockback")
		assert_almost_eq(enemy.velocity.x, enemy._impulse.x, 0.01)
		previous = enemy.velocity.x
	assert_eq(enemy.state, Grunt.State.APPROACH)


func test_disabling_ai_during_lunge_clears_cached_attack_velocity() -> void:
	var enemy: Grunt = _actor(true) as Grunt
	enemy.state = Grunt.State.LUNGE
	enemy._direction = Vector3.RIGHT
	enemy._remaining = enemy.definition.attack_active_time
	await get_tree().physics_frame
	_tick(enemy)
	assert_gt(enemy._locomotion_velocity.x, 10.0)
	enemy.set_ai_enabled(false)
	var at: Vector3 = enemy.position
	await get_tree().physics_frame
	_tick(enemy)
	assert_almost_eq(enemy.position, at, Vector3.ONE * 0.01)
	assert_almost_eq(enemy.velocity.x, 0.0, 0.001)


func test_external_velocity_reset_does_not_restore_cached_motion() -> void:
	var enemy: Grunt = _actor(true) as Grunt
	enemy.state = Grunt.State.LUNGE
	enemy._direction = Vector3.RIGHT
	enemy._remaining = enemy.definition.attack_active_time
	await get_tree().physics_frame
	_tick(enemy)
	assert_gt(enemy._locomotion_velocity.x, 10.0)
	# Matches ShaderLabCombatPreview's reset/distance controls.
	enemy.state = Grunt.State.APPROACH
	enemy.set_ai_enabled(false)
	enemy.velocity = Vector3.ZERO
	var at: Vector3 = enemy.position
	await get_tree().physics_frame
	_tick(enemy)
	assert_almost_eq(enemy.position, at, Vector3.ONE * 0.01)
	assert_almost_eq(enemy.velocity.x, 0.0, 0.001)


func test_external_stop_after_full_run_does_not_start_release_skid() -> void:
	var enemy: Grunt = _actor(true) as Grunt
	for frame: int in 30:
		await get_tree().physics_frame
		_tick(enemy)
	assert_gt(enemy.run_motion.run_time, enemy.movement_profile.skid_min_time)
	enemy.set_ai_enabled(false)
	enemy.velocity = Vector3.ZERO
	var at: Vector3 = enemy.position
	await get_tree().physics_frame
	_tick(enemy)
	assert_false(enemy.run_motion.is_sliding())
	assert_almost_eq(enemy.position, at, Vector3.ONE * 0.01)
	assert_almost_eq(enemy.velocity.x, 0.0, 0.001)
	enemy.set_ai_enabled(true)
	await get_tree().physics_frame
	_tick(enemy)
	assert_gt(enemy.velocity.x, 0.0)
	assert_eq((enemy as SparringPartner)._animator.current_animation_name(), &"run_launch")


func test_real_arena_enemy_pursuit_matches_run_speed_and_faces_target() -> void:
	var scene: Node = (load("res://rooms/arena_main.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var room: ArenaMainController = scene.get_node("WorldViewport/ArenaWorld") as ArenaMainController
	room.encounter_director.start()
	room.encounter_director.set_physics_process(false)
	room.player.enable_player_input = false
	room.player.set_physics_process(false)
	for node: Node in room.encounter_director.get_children():
		node.set_physics_process(false)
	var enemy: SparringPartner = room.encounter_director.get_child(0) as SparringPartner
	enemy.global_position = room.player.global_position + Vector3(-6, 0, 0)
	enemy.state = Grunt.State.APPROACH
	for frame: int in 30:
		await get_tree().physics_frame
		_tick(enemy)
	assert_eq(enemy.state, Grunt.State.APPROACH)
	assert_gt(enemy.global_basis.z.x, 0.9)
	assert_eq(enemy._animator.current_animation_name(), &"run")
	assert_almost_eq(enemy._animator._anim_player.speed_scale, enemy._animator.run_rate_for(enemy.definition.move_speed), 0.02)
