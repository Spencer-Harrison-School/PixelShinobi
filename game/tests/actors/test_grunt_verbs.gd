extends GutTest
## Grunt + nature verbs: hits from NatureVerbs and real jutsu shapes apply statuses through
## take_hit(), and the statuses tick and expire on the grunt.

const GRUNT := preload("res://actors/enemies/grunt.tscn")

var def: EnemyDef
var ember: Nature
var tide: Nature
var spark: Nature
var world: Node3D


func before_all() -> void:
	def = load("res://data/enemies/grunt.tres")
	ember = load("res://data/natures/ember.tres")
	tide = load("res://data/natures/tide.tres")
	spark = load("res://data/natures/spark.tres")


func before_each() -> void:
	world = add_child_autofree(Node3D.new())


func _grunt(at: Vector3 = Vector3.ZERO) -> Grunt:
	var g: Grunt = GRUNT.instantiate()
	g.definition = def
	g.target = null
	world.add_child(g)
	g.global_position = at
	return g


func _hit(n: Nature, damage: float, g: Grunt) -> void:
	g.take_hit(NatureVerbs.make_hit(NatureVerbs.resolve(n), damage, Vector3.RIGHT))


func test_ember_hit_burns_and_burn_expires() -> void:
	var g := _grunt()
	watch_signals(g)
	_hit(ember, 1.0, g)
	assert_true(g.has_status(StatusSet.BURNING))
	assert_signal_emitted_with_parameters(g, "status_changed", [StatusSet.BURNING, true])
	var before := g.health
	g._update_statuses(1.0)
	assert_almost_eq(before - g.health, ember.burn_dps, 0.001, "burn ticks on the grunt")
	g._update_statuses(ember.burn_duration)
	assert_false(g.has_status(StatusSet.BURNING))
	assert_signal_emitted_with_parameters(g, "status_changed", [StatusSet.BURNING, false])


func test_tide_hit_soaks_slows_and_pushes() -> void:
	var g := _grunt()
	_hit(tide, 1.0, g)
	assert_true(g.has_status(StatusSet.SOAKED))
	assert_true(g.has_status(StatusSet.SLOWED))
	assert_almost_eq(g.statuses.move_speed_factor(), 1.0 - tide.slow_amount, 0.0001)
	assert_gt(g._impulse.x, 0.0, "knockback reaches the grunt")


func test_spark_stun_holds_hit_stun() -> void:
	var g := _grunt()
	_hit(spark, 0.0, g)
	assert_true(g.has_status(StatusSet.STUNNED))
	assert_eq(g.state, Grunt.State.HIT_STUN)
	assert_gte(g._remaining, spark.stun_duration - 0.0001)


func test_grunt_attack_uses_hit_format() -> void:
	var g := _grunt()
	var hits: Array[Dictionary] = []
	g.attack_landed.connect(func(_t: Node3D, h: Dictionary) -> void: hits.append(h))
	var target: Node3D = add_child_autofree(Node3D.new())
	g.target = target
	g._try_attack()
	assert_eq(hits.size(), 1)
	assert_eq(Hit.damage_of(hits[0]), def.attack_damage)
	assert_eq(hits[0][Hit.SOURCE], g)
	assert_true(Hit.statuses_of(hits[0]) is Array)


func test_ember_bullet_hits_grunt_and_leaves_fire_patch() -> void:
	var g := _grunt(Vector3(0, 0, -4))
	var spawner := JutsuSpawner.new()
	spawner.world = world
	world.add_child(spawner)
	var cast := JutsuCast.create(load("res://data/jutsu/bullet.tres"), ember)
	cast.aim = Vector3.FORWARD
	var shape := spawner.spawn(cast) as BulletShape
	await wait_until(func() -> bool: return not is_instance_valid(shape) or shape.is_done(), 2.0)
	await wait_physics_frames(2)
	assert_true(is_instance_valid(g))
	assert_lt(g.health, def.max_health)
	assert_true(g.has_status(StatusSet.BURNING))
	assert_eq(world.get_children().filter(func(n: Node) -> bool: return n is GroundPatch).size(), 1)


func test_lethal_burn_kills_once() -> void:
	var g := _grunt()
	watch_signals(g)
	g.take_hit(Hit.make(0.0, Vector3.ZERO, [StatusSet.burning(10.0, 1000.0)] as Array[Dictionary]))
	g._update_statuses(0.1)
	g._update_statuses(0.1)
	assert_signal_emit_count(g, "died", 1)
