extends GutTest
## Grunt + nature verbs: hits from NatureVerbs and real jutsu shapes apply statuses through
## take_hit(), and the statuses tick and expire on the grunt.

const GRUNT := preload("res://actors/enemies/grunt.tscn")

var def: EnemyDef
var fire: Nature
var water: Nature
var lightning: Nature
var world: Node3D


func before_all() -> void:
	def = load("res://data/enemies/grunt.tres")
	fire = load("res://data/natures/fire.tres")
	water = load("res://data/natures/water.tres")
	lightning = load("res://data/natures/lightning.tres")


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


func test_fire_hit_burns_and_burn_expires() -> void:
	var g := _grunt()
	watch_signals(g)
	_hit(fire, 1.0, g)
	assert_true(g.has_status(StatusSet.BURNING))
	assert_signal_emitted_with_parameters(g, "status_changed", [StatusSet.BURNING, true])
	var before := g.health
	g._update_statuses(1.0)
	assert_almost_eq(before - g.health, fire.burn_dps, 0.001, "burn ticks on the grunt")
	g._update_statuses(fire.burn_duration)
	assert_false(g.has_status(StatusSet.BURNING))
	assert_signal_emitted_with_parameters(g, "status_changed", [StatusSet.BURNING, false])


func test_water_hit_soaks_slows_and_pushes() -> void:
	var g := _grunt()
	_hit(water, 1.0, g)
	assert_true(g.has_status(StatusSet.SOAKED))
	assert_true(g.has_status(StatusSet.SLOWED))
	assert_almost_eq(g.statuses.move_speed_factor(), 1.0 - water.slow_amount, 0.0001)
	assert_gt(g._impulse.x, 0.0, "knockback reaches the grunt")


func test_lightning_stun_holds_hit_stun() -> void:
	var g := _grunt()
	_hit(lightning, 0.0, g)
	assert_true(g.has_status(StatusSet.STUNNED))
	assert_eq(g.state, Grunt.State.HIT_STUN)
	assert_gte(g._remaining, lightning.stun_duration - 0.0001)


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


func test_fire_wall_hits_grunt_and_burns() -> void:
	var spawner := JutsuSpawner.new()
	spawner.world = world
	world.add_child(spawner)
	var cast := JutsuCast.create(load("res://data/jutsu/wall.tres"), fire)
	cast.aim = Vector3.FORWARD
	var shape := spawner.spawn(cast) as WallShape
	var g := _grunt(shape.global_position + Vector3(0, 0, -0.5))
	await wait_physics_frames(4)
	assert_true(is_instance_valid(g))
	assert_lt(g.health, def.max_health)
	assert_true(g.has_status(StatusSet.BURNING))


func test_lethal_burn_kills_once() -> void:
	var g := _grunt()
	watch_signals(g)
	g.take_hit(Hit.make(0.0, Vector3.ZERO, [StatusSet.burning(10.0, 1000.0)] as Array[Dictionary]))
	g._update_statuses(0.1)
	g._update_statuses(0.1)
	assert_signal_emit_count(g, "died", 1)
