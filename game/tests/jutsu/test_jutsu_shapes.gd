extends GutTest
## JutsuSpawner, Bullet and Wall: spawning, rank stats, placement, hits and natures.

var ember: Nature
var tide: Nature
var bullet: JutsuDef
var wall: JutsuDef
var world: Node3D
var spawner: JutsuSpawner


func before_all() -> void:
	ember = load("res://data/natures/ember.tres")
	tide = load("res://data/natures/tide.tres")
	bullet = load("res://data/jutsu/bullet.tres")
	wall = load("res://data/jutsu/wall.tres")


func before_each() -> void:
	world = add_child_autofree(Node3D.new())
	spawner = JutsuSpawner.new()
	spawner.world = world
	world.add_child(spawner)


func _cast(j: JutsuDef, n: Nature, rank: int = 1, aim: Vector3 = Vector3.FORWARD) -> JutsuCast:
	var c := JutsuCast.create(j, n, rank)
	c.aim = aim
	c.origin = Vector3.ZERO
	return c


func _dummy(at: Vector3) -> TrainingDummy:
	var d := TrainingDummy.new()
	world.add_child(d)
	d.global_position = at
	return d


func _patches() -> Array:
	return world.get_children().filter(func(n: Node) -> bool: return n is GroundPatch)


# --- Spawner -----------------------------------------------------------------------------

func test_library_jutsu_have_shape_scenes() -> void:
	assert_not_null(bullet.shape_scene)
	assert_not_null(wall.shape_scene)


func test_spawner_adds_shape_with_cast() -> void:
	watch_signals(spawner)
	var shape := spawner.spawn(_cast(bullet, ember)) as BulletShape
	assert_not_null(shape)
	assert_eq(shape.get_parent(), world)
	assert_eq(shape.cast.nature, ember)
	assert_signal_emitted(spawner, "jutsu_spawned")


func test_spawner_ignores_missing_scene() -> void:
	var j := JutsuDef.new()
	j.id = &"no_scene"
	assert_null(spawner.spawn(_cast(j, ember)))
	assert_null(spawner.spawn(null))


func test_rank_stats_come_from_jutsu_def() -> void:
	for rank in [1, 2, 3]:
		var shape := spawner.spawn(_cast(bullet, ember, rank)) as BulletShape
		assert_eq(shape.stats, bullet.rank_stats(rank), "rank %d" % rank)
	var w := spawner.spawn(_cast(wall, tide, 3)) as WallShape
	assert_eq(w.stats.size, wall.rank_stats(3).size)


# --- Bullet ------------------------------------------------------------------------------

func test_assist_picks_nearest_target_in_cone() -> void:
	var targets: Array[Vector3] = [
		Vector3(0, 0, -10),        # straight ahead, far
		Vector3(1, 0, -5),         # ~11 degrees off, nearer: wins
		Vector3(5, 0, -5),         # 45 degrees off: outside the cone
		Vector3(0, 0, 3),          # behind
	]
	var dir := BulletShape.assist_direction(Vector3.ZERO, Vector3.FORWARD, targets, 15.0, 14.0)
	assert_almost_eq(dir, Vector3(1, 0, -5).normalized(), Vector3.ONE * 0.0001)


func test_assist_keeps_aim_without_targets() -> void:
	var far: Array[Vector3] = [Vector3(0, 0, -30), Vector3(10, 0, 0)]
	var dir := BulletShape.assist_direction(Vector3.ZERO, Vector3.RIGHT, far, 15.0, 14.0)
	assert_almost_eq(dir, Vector3(0, 0, 0).direction_to(Vector3(10, 0, 0)), Vector3.ONE * 0.0001,
			"in cone and range")
	var none: Array[Vector3] = []
	assert_eq(BulletShape.assist_direction(Vector3.ZERO, Vector3.LEFT, none, 15.0, 14.0), Vector3.LEFT)


func test_bullet_flies_along_aim_and_expires_into_patch() -> void:
	var shape := spawner.spawn(_cast(bullet, ember, 1, Vector3.RIGHT)) as BulletShape
	var start := shape.global_position
	shape._physics_process(0.5)
	assert_gt(shape.global_position.x - start.x, 0.0)
	assert_almost_eq(shape.global_position.z, start.z, 0.0001)
	shape._physics_process(bullet.rank_stats(1).lifetime)
	assert_true(shape.is_done())
	assert_eq(_patches().size(), 1, "Ember bursts into a fire patch")
	assert_eq((_patches()[0] as GroundPatch).kind, Nature.GroundEffect.FIRE_PATCH)


func test_ember_bullet_hits_and_burns() -> void:
	var d := _dummy(Vector3(0, 0, -4))
	var hits: Array[Dictionary] = []
	d.hit_taken.connect(func(h: Dictionary) -> void: hits.append(h))
	var shape := spawner.spawn(_cast(bullet, ember)) as BulletShape
	await wait_until(func() -> bool: return not is_instance_valid(shape) or shape.is_done(), 2.0)
	await wait_physics_frames(2)
	assert_eq(hits.size(), 1)
	assert_almost_eq(Hit.damage_of(hits[0]), 10.0 * ember.damage_multiplier, 0.01)
	assert_lt(d.health, d.max_health)
	assert_true(d.statuses.has(StatusSet.BURNING))
	assert_eq(_patches().size(), 1)


func test_tide_bullet_knocks_back_and_soaks() -> void:
	var d := _dummy(Vector3(0, 0, -4))
	var shape := spawner.spawn(_cast(bullet, tide)) as BulletShape
	var hits: Array[Dictionary] = []
	d.hit_taken.connect(func(h: Dictionary) -> void: hits.append(h))
	await wait_until(func() -> bool: return not is_instance_valid(shape) or shape.is_done(), 2.0)
	await wait_physics_frames(2)
	assert_eq(hits.size(), 1)
	assert_lt(Hit.knockback_of(hits[0]).z, -1.0, "pushed along the shot")
	assert_true(d.statuses.has(StatusSet.SOAKED))
	assert_eq((_patches()[0] as GroundPatch).kind, Nature.GroundEffect.PUDDLE)


# --- Wall --------------------------------------------------------------------------------

func test_wall_is_perpendicular_to_aim() -> void:
	var t := WallShape.placement(Vector3(1, 0, 1), Vector3(1, 0, 0), 2.5)
	assert_almost_eq(t.origin, Vector3(3.5, 0, 1), Vector3.ONE * 0.0001)
	assert_almost_eq(-t.basis.z, Vector3.RIGHT, Vector3.ONE * 0.0001, "faces along the aim")
	assert_almost_eq(absf(t.basis.x.dot(Vector3.RIGHT)), 0.0, 0.0001, "runs across the aim")


func test_wall_pushes_away_on_each_side() -> void:
	var n := Vector3.FORWARD
	assert_eq(WallShape.push_direction(Vector3.ZERO, n, Vector3(0, 0, -1)), n)
	assert_eq(WallShape.push_direction(Vector3.ZERO, n, Vector3(0, 0, 1)), -n)


func test_wall_contact_applies_verbs_with_cooldown() -> void:
	var w := spawner.spawn(_cast(wall, tide, 1, Vector3.RIGHT)) as WallShape
	var d := _dummy(w.global_position + Vector3(0.6, 0, 0))
	var hits: Array[Dictionary] = []
	d.hit_taken.connect(func(h: Dictionary) -> void: hits.append(h))
	assert_true(w.try_contact(d))
	assert_false(w.try_contact(d), "once per contact_interval")
	assert_gt(Hit.knockback_of(hits[0]).x, 1.0, "Tide shoves it away from the wall")
	assert_true(d.statuses.has(StatusSet.SOAKED))


func test_ember_wall_burns_on_contact_in_physics() -> void:
	var w := spawner.spawn(_cast(wall, ember, 1, Vector3.FORWARD)) as WallShape
	var d := _dummy(w.global_position + Vector3(0, 0, -0.6))
	await wait_physics_frames(4)
	assert_true(d.statuses.has(StatusSet.BURNING))


func test_wall_expires_after_rank_lifetime() -> void:
	var w := spawner.spawn(_cast(wall, ember, 2)) as WallShape
	w._physics_process(wall.rank_stats(2).lifetime - 0.1)
	assert_false(w.is_done())
	w._physics_process(0.2)
	assert_true(w.is_done())
	assert_true(w.is_queued_for_deletion())


# --- A new nature needs no shape changes --------------------------------------------------

func test_third_nature_works_on_every_shape() -> void:
	var gale := Nature.new()
	gale.id = &"gale"
	gale.display_name = "Gale"
	gale.knockback = 9.0
	gale.slow_amount = 0.2
	gale.slow_duration = 1.0
	gale.effect_color = Color.AQUAMARINE
	for j: JutsuDef in [bullet, wall]:
		var shape := spawner.spawn(_cast(j, gale)) as JutsuShape
		assert_not_null(shape, j.id)
		assert_eq(shape.verbs.nature_id, &"gale")
	var w := spawner.spawn(_cast(wall, gale)) as WallShape
	var d := _dummy(w.global_position + Vector3(0, 0, -0.6))
	w.try_contact(d)
	assert_true(d.statuses.has(StatusSet.SLOWED))
