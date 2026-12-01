extends GutTest
## NatureVerbs: resolving a nature into verbs, building hits, and on-hit targeting.

var fire: Nature
var water: Nature
var lightning: Nature


class FakeEnemy:
	extends Node3D
	var hits: Array[Dictionary] = []
	var statuses := StatusSet.new()

	func take_hit(hit: Dictionary) -> void:
		hits.append(hit)
		statuses.apply_hit(hit)


func before_all() -> void:
	fire = load("res://data/natures/fire.tres")
	water = load("res://data/natures/water.tres")
	lightning = load("res://data/natures/lightning.tres")


func _ids(statuses: Array[Dictionary]) -> Array:
	return statuses.map(func(s: Dictionary) -> StringName: return s[StatusSet.ID])


func test_natures_load() -> void:
	assert_not_null(fire)
	assert_not_null(water)
	assert_not_null(lightning)


func test_fire_burns_spreads_and_leaves_fire() -> void:
	var p := NatureVerbs.resolve(fire)
	assert_eq(p.nature_id, &"fire")
	assert_eq(p.element, Element.Kind.FIRE)
	assert_gt(p.damage_multiplier, 1.0, "high damage")
	assert_eq(_ids(p.statuses()), [StatusSet.BURNING])
	assert_eq(p.ground_effect, Nature.GroundEffect.FIRE_PATCH)
	assert_eq(p.on_hit, Nature.OnHit.SPREAD)


func test_water_pushes_slows_soaks_and_leaves_puddle() -> void:
	var p := NatureVerbs.resolve(water)
	assert_lt(p.damage_multiplier, 1.0, "low damage")
	assert_eq(_ids(p.statuses()), [StatusSet.SLOWED, StatusSet.SOAKED])
	assert_eq(p.ground_effect, Nature.GroundEffect.PUDDLE)
	var hit := NatureVerbs.make_hit(p, 10.0, Vector3(3.0, 5.0, 0.0))
	assert_almost_eq(Hit.damage_of(hit), 10.0 * water.damage_multiplier, 0.0001)
	assert_almost_eq(Hit.knockback_of(hit), Vector3(water.knockback, 0.0, 0.0), Vector3.ONE * 0.0001,
			"knockback is flattened onto the ground and sized by the nature")


func test_lightning_is_stubbed_with_data() -> void:
	var p := NatureVerbs.resolve(lightning)
	assert_eq(p.element, Element.Kind.LIGHTNING)
	assert_eq(_ids(p.statuses()), [StatusSet.STUNNED])
	assert_eq(p.on_hit, Nature.OnHit.CHAIN)
	assert_eq(p.ground_effect, Nature.GroundEffect.ELECTRIFY)
	assert_null(GroundPatch.from_profile(p), "ELECTRIFY spawns nothing until milestone 2")


func test_hit_carries_source_element_and_extra_knockback() -> void:
	var src := Node.new()
	var hit := NatureVerbs.make_hit(NatureVerbs.resolve(fire), 8.0, Vector3.FORWARD, src,
			Vector3(1, 0, 2), 4.0)
	assert_eq(hit[Hit.SOURCE], src)
	assert_eq(hit[Hit.ELEMENT], Element.Kind.FIRE)
	assert_eq(hit[Hit.POSITION], Vector3(1, 0, 2))
	assert_almost_eq(Hit.knockback_of(hit).length(), fire.knockback + 4.0, 0.0001)
	src.free()


func test_zero_direction_gives_no_knockback() -> void:
	var hit := NatureVerbs.make_hit(NatureVerbs.resolve(water), 1.0, Vector3.UP)
	assert_eq(Hit.knockback_of(hit), Vector3.ZERO)


func test_finisher_scale_shrinks_reach_not_damage() -> void:
	var full := NatureVerbs.resolve(fire)
	var fin := NatureVerbs.for_finisher(fire)
	var k := fire.finisher_scale
	assert_almost_eq(fin.burn_duration, full.burn_duration * k, 0.0001)
	assert_almost_eq(fin.ground_effect_radius, full.ground_effect_radius * k, 0.0001)
	assert_almost_eq(fin.on_hit_radius, full.on_hit_radius * k, 0.0001)
	assert_almost_eq(fin.knockback, full.knockback * k, 0.0001)
	assert_eq(fin.damage_multiplier, full.damage_multiplier)
	assert_eq(fin.burn_dps, full.burn_dps)
	assert_gte(fin.on_hit_max_targets, 1)


func test_jutsu_overrides_apply_only_for_that_nature() -> void:
	var j := JutsuDef.new()
	j.id = &"test"
	j.nature_overrides = { &"water": { "knockback": 12.0, "ground_effect": Nature.GroundEffect.NONE } }
	var tp := NatureVerbs.resolve(water, j)
	assert_eq(tp.knockback, 12.0)
	assert_false(tp.has_ground_effect())
	assert_eq(NatureVerbs.resolve(fire, j).knockback, fire.knockback)
	assert_eq(water.knockback, NatureVerbs.resolve(water).knockback, "the Nature resource is untouched")


func test_for_cast_uses_cast_nature_and_jutsu() -> void:
	var cast := JutsuCast.create(load("res://data/jutsu/wall.tres"), water)
	assert_eq(NatureVerbs.for_cast(cast).nature_id, &"water")


func test_spread_picks_nearest_in_radius() -> void:
	var p := NatureVerbs.resolve(fire)
	p.on_hit_radius = 3.0
	p.on_hit_max_targets = 2
	var positions: Array[Vector3] = [
		Vector3.ZERO,            # 0: the primary target
		Vector3(2.5, 0, 0),      # 1
		Vector3(1, 0, 0),        # 2: nearest
		Vector3(10, 0, 0),       # 3: out of range
		Vector3(0, 0, 2),        # 4
	]
	assert_eq(NatureVerbs.on_hit_targets(p, Vector3.ZERO, 0, positions), [2, 4])


func test_chain_hops_from_target_to_target() -> void:
	var p := NatureVerbs.resolve(lightning)
	p.on_hit_radius = 3.0
	p.on_hit_max_targets = 3
	var positions: Array[Vector3] = [
		Vector3.ZERO, Vector3(2.5, 0, 0), Vector3(5, 0, 0), Vector3(7.5, 0, 0), Vector3(-5, 0, 0),
	]
	# Only index 1 is within 3 m of the hit; the chain then walks along the line.
	assert_eq(NatureVerbs.on_hit_targets(p, Vector3.ZERO, 0, positions), [1, 2, 3])


func test_soak_has_no_secondary_targets() -> void:
	var positions: Array[Vector3] = [Vector3.ZERO, Vector3(0.5, 0, 0)]
	assert_eq(NatureVerbs.on_hit_targets(NatureVerbs.resolve(water), Vector3.ZERO, 0, positions), [])


func test_spread_secondary_hit_is_burn_only() -> void:
	var hit := NatureVerbs.make_secondary_hit(NatureVerbs.resolve(fire), 10.0)
	assert_eq(Hit.damage_of(hit), 0.0)
	assert_eq(_ids(hit[Hit.STATUS]), [StatusSet.BURNING])


func test_deliver_hits_target_and_spreads_burn() -> void:
	var a: FakeEnemy = add_child_autofree(FakeEnemy.new())
	var b: FakeEnemy = add_child_autofree(FakeEnemy.new())
	var far: FakeEnemy = add_child_autofree(FakeEnemy.new())
	b.position = Vector3(1, 0, 0)
	far.position = Vector3(50, 0, 0)
	var others: Array[Node3D] = [a, b, far]
	NatureVerbs.deliver(NatureVerbs.resolve(fire), 10.0, a, Vector3.RIGHT, null, 0.0, others)
	assert_eq(a.hits.size(), 1)
	assert_almost_eq(Hit.damage_of(a.hits[0]), 10.0 * fire.damage_multiplier, 0.0001)
	assert_true(a.statuses.has(StatusSet.BURNING))
	assert_eq(b.hits.size(), 1, "spread reaches the neighbor")
	assert_true(b.statuses.has(StatusSet.BURNING))
	assert_eq(far.hits.size(), 0)
	# Statuses applied through take_hit expire on their own.
	a.statuses.tick(fire.burn_duration + 0.01)
	assert_false(a.statuses.has(StatusSet.BURNING))


func test_deliver_soaks_target_through_take_hit() -> void:
	var a: FakeEnemy = add_child_autofree(FakeEnemy.new())
	var b: FakeEnemy = add_child_autofree(FakeEnemy.new())
	b.position = Vector3(0.5, 0, 0)
	var others: Array[Node3D] = [a, b]
	NatureVerbs.deliver(NatureVerbs.resolve(water), 10.0, a, Vector3.RIGHT, null, 0.0, others)
	assert_true(a.statuses.has(StatusSet.SOAKED))
	assert_true(a.statuses.has(StatusSet.SLOWED))
	assert_eq(b.hits.size(), 0, "soak doesn't spread")
	a.statuses.tick(maxf(water.soak_duration, water.slow_duration) + 0.01)
	assert_eq(a.statuses.ids().size(), 0)
