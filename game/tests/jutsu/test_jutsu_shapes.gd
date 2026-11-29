extends GutTest
## JutsuSpawner and Wall shape: spawning, rank stats, placement, hits, and nature agnosticism.
## (Bullet jutsu was retired in T-072.)

var ember: Nature
var tide: Nature
var wall: JutsuDef
var infusion: JutsuDef
var world: Node3D
var spawner: JutsuSpawner


func before_all() -> void:
	ember = load("res://data/natures/ember.tres")
	tide = load("res://data/natures/tide.tres")
	wall = load("res://data/jutsu/wall.tres")
	infusion = load("res://data/jutsu/infusion.tres")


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


# --- Spawner -----------------------------------------------------------------------------

func test_library_jutsu_have_shape_scenes_and_icons() -> void:
	assert_not_null(wall.shape_scene)
	assert_not_null(wall.icon)
	assert_not_null(infusion.shape_scene)
	assert_not_null(infusion.icon)
	assert_false(ResourceLoader.exists("res://data/jutsu/bullet.tres"), "Bullet jutsu is retired")


func test_spawner_adds_shape_with_cast() -> void:
	watch_signals(spawner)
	var shape := spawner.spawn(_cast(wall, ember)) as WallShape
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
		var w := spawner.spawn(_cast(wall, tide, rank)) as WallShape
		assert_eq(w.stats, wall.rank_stats(rank), "rank %d" % rank)
		assert_eq(w.stats.size, wall.rank_stats(rank).size)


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

func test_custom_nature_works_on_wall_shape() -> void:
	var gale := Nature.new()
	gale.id = &"gale_custom"
	gale.display_name = "Gale"
	gale.knockback = 9.0
	gale.slow_amount = 0.2
	gale.slow_duration = 1.0
	gale.effect_color = Color.AQUAMARINE
	var w := spawner.spawn(_cast(wall, gale)) as WallShape
	assert_not_null(w)
	assert_eq(w.verbs.nature_id, &"gale_custom")
	var d := _dummy(w.global_position + Vector3(0, 0, -0.6))
	w.try_contact(d)
	assert_true(d.statuses.has(StatusSet.SLOWED))
