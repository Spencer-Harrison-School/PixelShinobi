extends GutTest
## T-120: thrown ninja tools snap fully onto an enemy inside a narrow (60-degree total) aim cone
## out to the tool's throw range; taijutsu lock prefers enemies in front of the player.

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT: PackedScene = preload("res://actors/enemies/grunt.tscn")
const WIND: TaijutsuStyle = preload("res://data/taijutsu/wind_step.tres")
const PALM: TaijutsuStyle = preload("res://data/taijutsu/gentle_palm.tres")
const RANGE: float = 10.0
const R: float = 4.0

var world: Node3D


func _at(degrees: float, distance: float) -> Vector3:
	# Positive degrees turn right of forward (-Z).
	return Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(degrees)) * distance


func _snap(targets: Array[Vector3], requested: Vector3 = Vector3.FORWARD, is_clear: Callable = Callable()) -> int:
	return TaijutsuSelector.throw_snap_target(Vector3.ZERO, requested, targets, 60.0, RANGE, is_clear)


func _lock(targets: Array[Vector3], requested: Vector3 = Vector3.FORWARD) -> int:
	return TaijutsuSelector.lock_target(Vector3.ZERO, requested, targets, R, 225.0, 0.5, Callable(), 90.0, 1.0)


# --- Pure throw snap -----------------------------------------------------------------------

func test_throw_cone_edges() -> void:
	assert_eq(_snap([_at(29.9, 5.0)]), 0, "inside the cone")
	assert_eq(_snap([_at(-30.0, 5.0)]), 0, "exactly on the edge is eligible")
	assert_eq(_snap([_at(30.2, 5.0)]), -1, "just outside the cone")
	assert_eq(_snap([_at(90.0, 1.0)]), -1, "close but beside the player: not snapped")
	assert_eq(_snap([_at(180.0, 1.0)]), -1, "never behind")


func test_throw_range_edges() -> void:
	assert_eq(_snap([_at(0.0, RANGE)]), 0)
	assert_eq(_snap([_at(0.0, RANGE + 0.01)]), -1)
	assert_eq(TaijutsuSelector.throw_snap_target(Vector3.ZERO, Vector3.FORWARD, [_at(0.0, 2.0)] as Array[Vector3], 60.0, 0.0), -1)
	assert_eq(TaijutsuSelector.throw_snap_target(Vector3.ZERO, Vector3.FORWARD, [_at(0.0, 2.0)] as Array[Vector3], 0.0, RANGE), -1, "cone 0 = snap off")


func test_angle_beats_distance_for_throws() -> void:
	# A farther enemy the player aimed straight at wins over a near one off to the side.
	assert_eq(_snap([_at(25.0, 2.0), _at(2.0, 8.0)]), 1)
	# At the same angle, the nearer one wins.
	assert_eq(_snap([_at(10.0, 8.0), _at(10.0, 3.0)]), 1)
	# Exact tie: lower index.
	assert_eq(_snap([_at(-10.0, 4.0), _at(10.0, 4.0)]), 0)


func test_throw_snap_blocked_targets_fall_through_and_no_target() -> void:
	var targets: Array[Vector3] = [_at(0.0, 6.0), _at(15.0, 4.0)]
	assert_eq(_snap(targets), 0)
	assert_eq(_snap(targets, Vector3.FORWARD, func(i: int) -> bool: return i != 0), 1)
	assert_eq(_snap(targets, Vector3.FORWARD, func(_i: int) -> bool: return false), -1)
	assert_eq(_snap([]), -1)
	assert_eq(_snap([Vector3.INF]), -1)
	assert_eq(_snap([_at(0.0, 3.0)], Vector3.ZERO), 0, "zero aim falls back to forward")


func test_tool_data() -> void:
	for id: StringName in [&"kunai", &"shuriken"]:
		var tool: NinjaToolDef = NinjaToolDef.find(id)
		assert_almost_eq(tool.throw_snap_cone_degrees, 60.0, 0.001, "%s cone" % id)
		assert_true(tool.is_throw_move(tool.b_move), "%s B throws" % id)
		assert_gt(tool.throw_snap_reach(), 5.0, "%s reaches across the screen" % id)
	var shuriken: NinjaToolDef = NinjaToolDef.find(&"shuriken")
	assert_almost_eq(shuriken.throw_snap_reach(), shuriken.projectile_speed * shuriken.projectile_lifetime, 0.001, "derived from flight")
	assert_true(shuriken.is_throw_move(shuriken.link_move), "the shuriken fan throws")
	assert_eq(NinjaToolDef.find(&"giant_shuriken").throw_snap_cone_degrees, 0.0, "giant shuriken left out of the snap for now")
	var kunai: NinjaToolDef = NinjaToolDef.find(&"kunai")
	assert_false(kunai.is_throw_move(kunai.link_move), "kunai pull link is not a throw")
	var sword: NinjaToolDef = NinjaToolDef.find(&"sword")
	assert_false(sword.is_throw_move(sword.b_move), "twin spin is not a throw")
	assert_false(sword.is_throw_move(sword.link_move))


# --- Pure facing-weighted lock -------------------------------------------------------------

func test_front_enemy_beats_nearer_rear_and_side_enemies() -> void:
	assert_eq(_lock([_at(170.0, 1.0), _at(0.0, 3.5)]), 1, "front beats a nearer enemy behind")
	assert_eq(_lock([_at(90.0, 1.0), _at(40.0, 3.9)]), 1, "front-cone edge beats a nearer one at the side")
	assert_eq(_lock([_at(-180.0, 0.5), _at(45.0, 4.0)]), 1, "front cone edge is inclusive")


func test_rear_or_side_enemy_is_still_chosen_when_nobody_is_in_front() -> void:
	assert_eq(_lock([_at(170.0, 1.5)]), 0, "alone behind")
	# 170 deg at 1.0 m scores 1.94; 80 deg at 1.2 m scores 1.73.
	assert_eq(_lock([_at(170.0, 1.0), _at(80.0, 1.2)]), 1, "side beats behind when its weighted score is lower")
	assert_eq(_lock([_at(170.0, 0.5), _at(100.0, 3.5)]), 0, "a much nearer rear enemy still wins outside the front")
	assert_eq(_lock([_at(140.0, 2.5)]), -1, "outside every zone")


func test_angle_weighs_against_distance_inside_the_front_cone() -> void:
	# 0 deg at 2.5 m scores 2.5; 40 deg at 2.0 m scores 2.0 * (1 + 40/180) = 2.44.
	assert_eq(_lock([_at(0.0, 2.5), _at(40.0, 2.0)]), 1)
	# 0 deg at 2.3 m scores 2.3 and wins.
	assert_eq(_lock([_at(0.0, 2.3), _at(40.0, 2.0)]), 0)


func test_weighted_lock_ties_and_defaults() -> void:
	assert_eq(_lock([_at(-30.0, 2.0), _at(30.0, 2.0)]), 0, "equal score and angle: lower index")
	assert_eq(_lock([_at(30.0, 2.0), _at(-30.0, 2.0)]), 0)
	assert_eq(_lock([_at(-30.0, 2.0), _at(30.0, 2.0)], _at(5.0, 1.0)), 1, "smaller angle wins")
	# Front 0 / weight 0 is T-110's plain nearest-wins.
	assert_eq(TaijutsuSelector.lock_target(Vector3.ZERO, Vector3.FORWARD, [_at(0.0, 1.6), _at(170.0, 1.0)] as Array[Vector3], R, 225.0, 0.5), 1)
	for style: TaijutsuStyle in [WIND, PALM]:
		assert_almost_eq(style.lock_front_degrees, 90.0, 0.001)
		assert_almost_eq(style.lock_facing_weight, 1.0, 0.001)


# --- Scene integration ---------------------------------------------------------------------

func _player(tool_id: StringName) -> PlayerController:
	world = Node3D.new()
	add_child_autofree(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	player.gravity = 0.0
	player.collision_mask &= ~MeleeHitbox.ENEMIES_LAYER_MASK
	player.feedback_profile = player.feedback_profile.duplicate() as CombatFeedbackProfile
	player.feedback_profile.enabled = false
	world.add_child(player)
	player.set_physics_process(false)
	player.weave_input.set_physics_process(false)
	player.aim_assist_enabled = true
	player.aim_assist_strength = 0.75
	player.facing = Vector3.FORWARD
	if tool_id != &"":
		player.set_ninja_tool(tool_id)
	return player


func _grunt(at: Vector3) -> Grunt:
	var grunt: Grunt = GRUNT.instantiate() as Grunt
	grunt.definition = (load("res://data/enemies/grunt.tres") as EnemyDef).duplicate() as EnemyDef
	grunt.definition.max_health = 1000.0
	grunt.set_ai_enabled(false)
	world.add_child(grunt)
	grunt.global_position = at
	grunt.set_physics_process(false)
	return grunt


func _release(player: PlayerController, move: TaijutsuMove) -> void:
	player.taijutsu.advance(move.startup + 0.001)


func _fly(projectile: NinjaToolProjectile, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds and projectile.state == NinjaToolProjectile.State.FLIGHT:
		projectile.step(1.0 / 60.0)
		t += 1.0 / 60.0


func _throw_snaps_fully_and_hits_a_far_enemy(id: StringName) -> NinjaToolProjectile:
	var player: PlayerController = _player(id)
	var at: Vector3 = _at(25.0, 7.0)
	var grunt: Grunt = _grunt(at)
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_throw(), "%s throws" % id)
	var to_grunt: Vector3 = Vector3(at.x, 0.0, at.z).normalized()
	assert_almost_eq(player._strike_aim.angle_to(to_grunt), 0.0, 0.001, "%s full snap at start (assist strength < 1)" % id)
	assert_almost_eq(player.facing.angle_to(to_grunt), 0.0, 0.001)
	assert_eq(player._throw_target, grunt)
	_release(player, player.tool_definition.b_move)
	var projectile: NinjaToolProjectile = player._tool_projectiles.back()
	assert_almost_eq(projectile.direction.angle_to(to_grunt), 0.0, 0.01, "%s flies at the enemy" % id)
	_fly(projectile, 1.5)
	assert_lt(grunt.health, 1000.0, "%s hits the snapped enemy at 7 m" % id)
	return projectile


func test_shuriken_throw_snaps_fully_and_hits_a_far_enemy() -> void:
	await _throw_snaps_fully_and_hits_a_far_enemy(&"shuriken")


func test_kunai_throw_snaps_fully_and_sticks_in_a_far_enemy() -> void:
	var projectile: NinjaToolProjectile = await _throw_snaps_fully_and_hits_a_far_enemy(&"kunai")
	assert_not_null(projectile.stuck_host(), "the kunai (and its wire) sticks in the snapped enemy")
	assert_true(projectile.stuck_host() is Grunt)


func test_outside_the_cone_throws_straight() -> void:
	var player: PlayerController = _player(&"shuriken")
	_grunt(_at(35.0, 4.0))
	_grunt(_at(120.0, 1.5))
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_throw())
	assert_null(player._throw_target)
	assert_almost_eq(player._strike_aim.angle_to(Vector3.FORWARD), 0.0, 0.0001)


func test_assist_off_disables_the_snap() -> void:
	var player: PlayerController = _player(&"kunai")
	player.aim_assist_enabled = false
	_grunt(_at(10.0, 4.0))
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_throw())
	assert_null(player._throw_target)
	assert_almost_eq(player._strike_aim.angle_to(Vector3.FORWARD), 0.0, 0.0001)


func test_throw_reaims_at_release_when_the_target_moved() -> void:
	var player: PlayerController = _player(&"shuriken")
	var grunt: Grunt = _grunt(_at(10.0, 5.0))
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_throw())
	grunt.global_position = _at(-20.0, 5.0)
	_release(player, player.tool_definition.b_move)
	var projectile: NinjaToolProjectile = player._tool_projectiles.back()
	assert_almost_eq(projectile.direction.angle_to(_at(-20.0, 1.0).normalized()), 0.0, 0.01)


func test_dead_and_walled_enemies_are_not_snapped() -> void:
	var player: PlayerController = _player(&"shuriken")
	var dead: Grunt = _grunt(_at(0.0, 3.0))
	dead.state = Grunt.State.DEAD
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 3.0, 0.3)
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	var walled_at: Vector3 = _at(20.0, 6.0)
	wall.global_position = walled_at * 0.5 + Vector3.UP
	wall.look_at(Vector3(walled_at.x, 1.0, walled_at.z), Vector3.UP)
	_grunt(walled_at)
	var open: Grunt = _grunt(_at(-25.0, 6.0))
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_throw())
	assert_eq(player._throw_target, open, "skips the dead and the walled-off enemy")


func test_shuriken_fan_centers_on_the_snapped_enemy() -> void:
	var player: PlayerController = _player(&"shuriken")
	var at: Vector3 = _at(20.0, 5.0)
	_grunt(at)
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_link())
	var to_grunt: Vector3 = Vector3(at.x, 0.0, at.z).normalized()
	assert_almost_eq(player._strike_aim.angle_to(to_grunt), 0.0, 0.001)
	_release(player, player.tool_definition.link_move)
	var sum: Vector3 = Vector3.ZERO
	for projectile: NinjaToolProjectile in player._tool_projectiles:
		sum += projectile.direction
	assert_almost_eq(sum.normalized().angle_to(to_grunt), 0.0, 0.01, "fan centre line on the enemy")


func test_giant_shuriken_throws_straight() -> void:
	var player: PlayerController = _player(&"giant_shuriken")
	_grunt(_at(10.0, 5.0))
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_throw())
	assert_null(player._throw_target, "giant shuriken has no snap (dropped from T-120)")
	assert_almost_eq(player._strike_aim.angle_to(Vector3.FORWARD), 0.0, 0.0001)


func test_sword_twin_spin_is_unchanged() -> void:
	var player: PlayerController = _player(&"sword")
	_grunt(_at(20.0, 2.0))
	await wait_physics_frames(2)
	assert_true(player.trigger_tool_throw())
	assert_null(player._throw_target, "twin spin never uses the throw snap")


func _taijutsu_prefers_the_enemy_in_front(style: TaijutsuStyle) -> void:
	var player: PlayerController = _player(&"")
	player.set_physics_process(true)
	player.set_taijutsu_style(style)
	var reach: float = style.moves[0].pressure_reach
	_grunt(_at(175.0, reach * 0.3))
	var ahead: Grunt = _grunt(_at(15.0, reach * 0.9))
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack())
	assert_eq(player._lock_target, ahead, "%s: front enemy wins over a nearer one behind" % style.id)


func test_wind_step_prefers_the_enemy_in_front() -> void:
	await _taijutsu_prefers_the_enemy_in_front(WIND)


func test_gentle_palm_prefers_the_enemy_in_front() -> void:
	await _taijutsu_prefers_the_enemy_in_front(PALM)


func test_taijutsu_still_turns_to_a_rear_enemy_when_the_front_is_empty() -> void:
	var player: PlayerController = _player(&"")
	player.set_physics_process(true)
	player.set_taijutsu_style(WIND)
	var behind: Grunt = _grunt(_at(175.0, WIND.moves[0].pressure_reach * 0.3))
	_grunt(_at(0.0, 20.0)) # far ahead, out of range
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack())
	assert_eq(player._lock_target, behind)
	var to_behind: Vector3 = Vector3(behind.global_position.x, 0.0, behind.global_position.z).normalized()
	assert_almost_eq(player._strike_aim.angle_to(to_behind), 0.0, 0.001)
