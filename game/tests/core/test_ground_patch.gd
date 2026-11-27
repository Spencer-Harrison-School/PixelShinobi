extends GutTest
## GroundPatch: fire patches and puddles spawn from a nature's verbs, tick, and expire.

var ember: Nature
var tide: Nature


func before_all() -> void:
	ember = load("res://data/natures/ember.tres")
	tide = load("res://data/natures/tide.tres")


func test_ember_builds_fire_patch() -> void:
	var g := GroundPatch.from_profile(NatureVerbs.resolve(ember))
	assert_not_null(g)
	assert_eq(g.kind, Nature.GroundEffect.FIRE_PATCH)
	assert_eq(g.radius, ember.ground_effect_radius)
	assert_eq(g.duration, ember.ground_effect_duration)
	var hit := g.tick_hit()
	assert_almost_eq(Hit.damage_of(hit), ember.ground_effect_dps * g.tick_interval, 0.0001)
	assert_eq(Hit.statuses_of(hit)[0][StatusSet.ID], StatusSet.BURNING)
	g.free()


func test_tide_builds_puddle_that_soaks() -> void:
	var g := GroundPatch.from_profile(NatureVerbs.resolve(tide))
	assert_eq(g.kind, Nature.GroundEffect.PUDDLE)
	var hit := g.tick_hit()
	assert_eq(Hit.statuses_of(hit)[0][StatusSet.ID], StatusSet.SOAKED)
	assert_eq(Hit.damage_of(hit), 0.0)
	g.free()


func test_no_ground_effect_builds_nothing() -> void:
	var p := NatureVerbs.resolve(ember)
	p.ground_effect = Nature.GroundEffect.NONE
	assert_null(GroundPatch.from_profile(p))
	assert_null(GroundPatch.from_profile(null))


func test_spawn_adds_to_tree_and_group() -> void:
	var parent: Node3D = add_child_autofree(Node3D.new())
	var g := GroundPatch.spawn(parent, NatureVerbs.resolve(ember), Vector3(2, 0, 3))
	assert_not_null(g)
	assert_eq(g.get_parent(), parent)
	assert_eq(g.global_position, Vector3(2, 0, 3))
	assert_true(g.is_in_group(&"ground_effects"))
	assert_eq(g.collision_layer, 1 << 5, "layer 6: ground_effects")
	assert_eq(g.collision_mask, 1 << 2, "mask 3: enemies")


func test_finisher_patch_is_smaller() -> void:
	var full := GroundPatch.from_profile(NatureVerbs.resolve(ember))
	var fin := GroundPatch.from_profile(NatureVerbs.for_finisher(ember))
	assert_lt(fin.radius, full.radius)
	assert_lt(fin.duration, full.duration)
	full.free()
	fin.free()


func test_ticks_and_expires() -> void:
	var g := GroundPatch.from_profile(NatureVerbs.resolve(ember))
	g.tick_interval = 0.5
	g.duration = 2.0
	watch_signals(g)
	assert_eq(g.advance(0.3), 0)
	assert_eq(g.advance(0.3), 1)
	assert_eq(g.advance(1.0), 2)
	assert_false(g.is_expired())
	g.advance(0.5)
	assert_true(g.is_expired())
	assert_signal_emit_count(g, "expired", 1)
	assert_eq(g.advance(1.0), 0, "an expired effect does nothing")
	assert_signal_emit_count(g, "expired", 1)
	g.free()


func test_expired_effect_frees_itself() -> void:
	var parent: Node3D = add_child_autofree(Node3D.new())
	var g := GroundPatch.spawn(parent, NatureVerbs.resolve(tide), Vector3.ZERO)
	g._physics_process(g.duration + 0.1)
	assert_true(g.is_queued_for_deletion())
