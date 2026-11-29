extends GutTest
## T-065: melee aim assist, limited magnetism, generous player hitboxes, precise enemy hitboxes
## and split projectile volumes.

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT: PackedScene = preload("res://actors/enemies/grunt.tscn")


func _move(lunge: float = 0.4, magnetism: float = 0.25) -> TaijutsuMove:
	var move := TaijutsuMove.new()
	move.id = &"test"
	move.animation = &"light_1"
	move.startup = 0.1
	move.active = 0.1
	move.lunge = lunge
	move.magnetism = magnetism
	return move


func _player() -> PlayerController:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	return player


func _grunt(at: Vector3) -> Grunt:
	var grunt: Grunt = GRUNT.instantiate() as Grunt
	grunt.definition = load("res://data/enemies/grunt.tres")
	add_child_autofree(grunt)
	grunt.global_position = at
	grunt.set_physics_process(false)
	return grunt


# --- Pure assist ---------------------------------------------------------------------------

func test_assist_target_respects_cone_and_range() -> void:
	var targets: Array[Vector3] = [
		Vector3(2.0, 0.0, 0.0),           # 90° off: outside a 35° cone
		Vector3(0.0, 0.0, -5.0),          # straight ahead but out of range
		Vector3(0.6, 0.0, -1.5),          # ~22° off, in range
	]
	assert_eq(TaijutsuSelector.assist_target(Vector3.ZERO, Vector3.FORWARD, targets, 35.0, 3.0), 2)
	assert_eq(TaijutsuSelector.assist_target(Vector3.ZERO, Vector3.FORWARD, targets, 15.0, 3.0), -1)
	assert_eq(TaijutsuSelector.assist_target(Vector3.ZERO, Vector3.FORWARD, targets, 35.0, 0.0), -1)


func test_assist_prefers_what_the_player_aimed_at() -> void:
	# A near enemy off to the side must not steal a strike aimed at a farther one.
	var targets: Array[Vector3] = [Vector3(0.7, 0.0, -0.8), Vector3(0.05, 0.0, -2.4)]
	assert_eq(TaijutsuSelector.assist_target(Vector3.ZERO, Vector3.FORWARD, targets, 50.0, 3.0), 1)


func test_assist_strength_scales_the_turn() -> void:
	var target := Vector3(1.0, 0.0, -1.0)  # 45° right of forward
	var off: Vector3 = TaijutsuSelector.assist_direction(Vector3.ZERO, Vector3.FORWARD, target, 0.0)
	var half: Vector3 = TaijutsuSelector.assist_direction(Vector3.ZERO, Vector3.FORWARD, target, 0.5)
	var full: Vector3 = TaijutsuSelector.assist_direction(Vector3.ZERO, Vector3.FORWARD, target, 1.0)
	assert_almost_eq(off.angle_to(Vector3.FORWARD), 0.0, 0.0001)
	assert_almost_eq(rad_to_deg(half.angle_to(Vector3.FORWARD)), 22.5, 0.01)
	assert_almost_eq(full.angle_to(target.normalized()), 0.0, 0.0001)


# --- Magnetism -----------------------------------------------------------------------------

func test_magnetism_is_small_and_never_a_dash() -> void:
	var move := _move(0.4, 0.25)
	var reach: float = move.strike_reach()
	assert_almost_eq(TaijutsuSelector.magnetism_pull(move, reach + 0.1), 0.1, 0.0001)
	assert_almost_eq(TaijutsuSelector.magnetism_pull(move, reach + 5.0), 0.2, 0.0001,
		"capped at the startup step even when magnetism allows more")
	assert_almost_eq(TaijutsuSelector.magnetism_pull(move, 0.0), -0.2, 0.0001,
		"shortening never runs the step backwards")
	assert_almost_eq(TaijutsuSelector.magnetism_pull(move, reach + 5.0, 0.5), 0.125, 0.0001,
		"player strength scales the pull")
	assert_eq(TaijutsuSelector.magnetism_pull(move, reach + 5.0, 0.0), 0.0)


func test_moves_without_a_step_never_pull() -> void:
	assert_eq(TaijutsuSelector.magnetism_pull(_move(0.0, 0.5), 3.0), 0.0)


func test_player_pull_rides_the_startup_step_only() -> void:
	var player := _player()
	var move := _move(0.4, 0.25)
	player.taijutsu.current_move = move
	player._strike_pull = 0.15
	player._pull_applied = 0.0
	var total: float = 0.0
	for i: int in 20:
		player.taijutsu.move_elapsed = minf(0.2, (i + 1) * 0.01)
		var share: float = player._pull_delta()
		# Linear travel: the pull share tracks the step share within startup, then stops.
		var step_share: float = move.travel_at(minf(player.taijutsu.move_elapsed, move.startup)) - move.travel_at(minf(i * 0.01, move.startup))
		assert_almost_eq(share, step_share / move.startup_travel() * 0.15, 0.0001)
		total += share
	assert_almost_eq(total, 0.15, 0.0001)


# --- Player integration --------------------------------------------------------------------

func test_strike_snaps_toward_enemy_inside_cone() -> void:
	var player := _player()
	_grunt(Vector3(0.8, 0.0, -1.6))  # ~27° right of the player's forward facing
	await get_tree().physics_frame
	player.aim_assist_strength = 1.0
	assert_true(player.trigger_light_attack())
	var to_enemy: Vector3 = Vector3(0.8, 0.0, -1.6).normalized()
	assert_almost_eq(player._strike_aim.angle_to(to_enemy), 0.0, 0.01)


func test_assist_can_be_turned_off() -> void:
	var player := _player()
	_grunt(Vector3(0.8, 0.0, -1.6))
	await get_tree().physics_frame
	player.aim_assist_enabled = false
	assert_true(player.trigger_light_attack())
	assert_almost_eq(player._strike_aim.angle_to(Vector3.FORWARD), 0.0, 0.0001)
	assert_eq(player._strike_pull, 0.0)


func test_enemy_outside_cone_is_ignored() -> void:
	var player := _player()
	_grunt(Vector3(1.5, 0.0, 0.0))
	await get_tree().physics_frame
	assert_true(player.trigger_light_attack())
	assert_almost_eq(player._strike_aim.angle_to(Vector3.FORWARD), 0.0, 0.0001)


# --- Hitboxes ------------------------------------------------------------------------------

func test_moves_can_strike_with_several_scaled_boxes() -> void:
	var move := _move()
	move.extra_hitboxes = [AABB(Vector3(-0.8, 0.5, -1.2), Vector3(0.4, 0.6, 0.6))]
	var boxes: Array[Dictionary] = MeleeHitbox.move_boxes(Vector3.ZERO, Vector3.FORWARD, move, Vector3.INF, 1.2)
	assert_eq(boxes.size(), 2)
	assert_almost_eq((boxes[0]["size"] as Vector3).x, move.hitbox_size.x * 1.2, 0.0001)
	assert_almost_eq((boxes[1]["transform"] as Transform3D).origin.x, -0.6, 0.0001)
	assert_almost_eq((boxes[1]["size"] as Vector3).z, 0.72, 0.0001)


func test_extra_box_hits_an_enemy_the_primary_box_misses() -> void:
	var player := _player()
	var grunt := _grunt(Vector3(-1.4, 0.0, -0.9))
	var move := _move()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	assert_eq(MeleeHitbox.query_enemies(space, Vector3.ZERO, Vector3.FORWARD, move, [player.get_rid()]).size(), 0)
	move.extra_hitboxes = [AABB(Vector3(-1.4, 0.4, -1.2), Vector3(0.6, 0.8, 0.6))]
	var hits: Array[Node3D] = MeleeHitbox.query_enemies(space, Vector3.ZERO, Vector3.FORWARD, move, [player.get_rid()])
	assert_eq(hits.size(), 1)
	assert_eq(hits[0], grunt)


func test_enemy_near_miss_does_not_hurt_player() -> void:
	var player := _player()
	var grunt := _grunt(Vector3.ZERO)
	grunt.target = player
	grunt._direction = Vector3.FORWARD
	await get_tree().physics_frame
	var full: float = player.health
	# Sidestepped out of the lunge lane (shoulder to shoulder), and just past the tip.
	for at: Vector3 in [Vector3(0.6, 0.0, -0.3), Vector3(0.0, 0.0, -0.8)]:
		player.global_position = at
		grunt._attack_hit = false
		grunt._try_attack()
		assert_eq(player.health, full, "near miss at %s must not hurt" % at)
	player.global_position = Vector3(0.1, 0.0, -0.7)
	grunt._attack_hit = false
	grunt._try_attack()
	assert_lt(player.health, full, "a clean hit in the lane still lands")


func test_enemy_hit_test_is_tight() -> void:
	assert_true(Grunt.hit_connects(Vector3(0.0, 0.0, -0.74), Vector3.FORWARD, 0.75, 40.0))
	assert_false(Grunt.hit_connects(Vector3(0.0, 0.0, -0.76), Vector3.FORWARD, 0.75, 40.0))
	assert_false(Grunt.hit_connects(Vector3(0.5, 0.0, -0.5), Vector3.FORWARD, 0.75, 40.0))


# --- Projectiles ---------------------------------------------------------------------------

func test_bullet_has_separate_enemy_world_and_breakable_volumes() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var spawner := JutsuSpawner.new()
	spawner.world = world
	world.add_child(spawner)
	var bullet: JutsuDef = load("res://data/jutsu/bullet.tres")
	var cast := JutsuCast.create(bullet, load("res://data/natures/ember.tres"))
	cast.aim = Vector3.FORWARD
	var shape := spawner.spawn(cast) as BulletShape
	var size: float = cast.stats().size
	assert_eq(shape._area.collision_mask, JutsuShape.LAYER_ENEMIES)
	assert_eq(shape._world_area.collision_mask, JutsuShape.LAYER_WORLD)
	assert_eq(shape._breakable_area.collision_mask, JutsuShape.LAYER_BREAKABLES)
	assert_almost_eq(shape.volume_radius(shape._area), size * bullet.enemy_hit_scale, 0.0001)
	assert_almost_eq(shape.volume_radius(shape._world_area), size * bullet.world_hit_scale, 0.0001)
	assert_gt(shape.volume_radius(shape._area), shape.volume_radius(shape._breakable_area))
	assert_gt(shape.volume_radius(shape._breakable_area), shape.volume_radius(shape._world_area))
