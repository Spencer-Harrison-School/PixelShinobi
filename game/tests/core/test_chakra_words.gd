extends GutTest
## Comprehensive unit + integration tests for T-072 nature-bound Chakra Words:
## - Pure ChakraWordMatcher (nature filtering, single vs Empowered twin weave, recipe uniqueness)
## - Pure ChakraWordState (durations, scaling, expiry, stat modifiers)
## - Stacking BLEEDING status in StatusSet
## - All 5 nature buff effects (Fire AoE, Water morphing cleave + heal, Lightning speed + arc,
##   Earth durability/poise + knockback, Wind rapid gust + stacking bleed)

const WORD_PATHS: Array[String] = [
	"res://data/chakra_words/ember_detonation.tres",
	"res://data/chakra_words/tide_abyssal_cleave.tres",
	"res://data/chakra_words/spark_volt_velocity.tres",
	"res://data/chakra_words/stone_iron_bastion.tres",
	"res://data/chakra_words/gale_rending_squall.tres",
]

var library: Array[ChakraWordDef] = []
var ember: Nature
var tide: Nature
var spark: Nature
var stone: Nature
var gale: Nature


class FakeEnemy:
	extends Node3D
	var hits: Array[Dictionary] = []
	var statuses := StatusSet.new()
	var total_damage: float = 0.0
	var last_knockback: Vector3 = Vector3.ZERO

	func take_hit(hit: Dictionary) -> void:
		hits.append(hit)
		total_damage += Hit.damage_of(hit)
		last_knockback = Hit.knockback_of(hit)
		statuses.apply_hit(hit)


class FakeCaster:
	extends Node3D
	var healed_total: float = 0.0

	func heal(amount: float) -> float:
		healed_total += amount
		return amount


func before_all() -> void:
	library.clear()
	for path: String in WORD_PATHS:
		var w: ChakraWordDef = load(path) as ChakraWordDef
		if w != null:
			library.append(w)
	ember = load("res://data/natures/ember.tres") as Nature
	tide = load("res://data/natures/tide.tres") as Nature
	spark = load("res://data/natures/spark.tres") as Nature
	stone = load("res://data/natures/stone.tres") as Nature
	gale = load("res://data/natures/gale.tres") as Nature


func _single(signs: Array[int]) -> WeaveResult:
	var r := WeaveResult.new()
	r.mode = WeaveResult.Mode.SINGLE
	r.right = signs
	return r


func _twin(left: Array[int], right: Array[int]) -> WeaveResult:
	var r := WeaveResult.new()
	r.mode = WeaveResult.Mode.TWIN
	r.left = left
	r.right = right
	return r


func test_all_five_nature_chakra_words_load_with_unique_recipes() -> void:
	assert_eq(library.size(), 5)
	var single_keys: Dictionary[String, StringName] = {}
	var twin_keys: Dictionary[String, StringName] = {}
	for w: ChakraWordDef in library:
		assert_true(w.is_valid(), "Word %s must be valid" % w.id)
		assert_true(w.has_twin_recipe(), "Word %s must define twin_recipe for Empowered tier" % w.id)
		assert_false(w.ink_title.is_empty(), "Word %s must have Japanese sumi-e ink_title" % w.id)
		var sk: String = ChakraWordMatcher.recipe_key(w, false)
		var tk: String = ChakraWordMatcher.recipe_key(w, true)
		assert_false(single_keys.has(sk), "Duplicate single recipe %s on %s" % [sk, w.id])
		assert_false(twin_keys.has(tk), "Duplicate twin recipe %s on %s" % [tk, w.id])
		single_keys[sk] = w.id
		twin_keys[tk] = w.id


func test_matcher_filters_by_nature_and_distinguishes_standard_vs_empowered() -> void:
	var ember_words: Array[ChakraWordDef] = ChakraWordMatcher.words_for_nature(ember, library)
	assert_eq(ember_words.size(), 1)
	var ew: ChakraWordDef = ember_words[0]

	# Empty weave -> NONE.
	assert_eq(ChakraWordMatcher.match_weave(WeaveResult.new(), ember_words).outcome, ChakraWordMatcher.Outcome.NONE)

	# Standard single weave -> MATCH, empowered = false.
	var r_std: ChakraWordMatcher.Result = ChakraWordMatcher.match_weave(_single(ew.recipe), ember_words)
	assert_true(r_std.is_match())
	assert_eq(r_std.word, ew)
	assert_false(r_std.empowered)

	# Twin weave with matching left + right -> MATCH, empowered = true.
	var r_emp: ChakraWordMatcher.Result = ChakraWordMatcher.match_weave(_twin(ew.twin_recipe, ew.recipe), ember_words)
	assert_true(r_emp.is_match())
	assert_eq(r_emp.word, ew)
	assert_true(r_emp.empowered)

	# Another nature's recipe fizzles when Ember is active.
	var tide_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(tide, library)[0]
	assert_true(ChakraWordMatcher.match_weave(_single(tide_word.recipe), ember_words).is_fizzle())


func test_stacking_bleed_in_status_set() -> void:
	var statuses := StatusSet.new()
	statuses.apply(StatusSet.bleeding(4.0, 2.0, 4, 1))
	assert_true(statuses.has(StatusSet.BLEEDING))
	assert_eq(statuses.stacks(StatusSet.BLEEDING), 1)
	assert_almost_eq(statuses.dps(StatusSet.BLEEDING), 2.0, 0.001)

	for _i: int in 5:
		statuses.apply(StatusSet.bleeding(4.0, 2.0, 4, 1))
	assert_eq(statuses.stacks(StatusSet.BLEEDING), 4, "Capped at max_stacks")
	assert_almost_eq(statuses.dps(StatusSet.BLEEDING), 8.0, 0.001)

	var dmg: float = statuses.tick(1.0)
	assert_almost_eq(dmg, 8.0, 0.001)


func test_fire_chakra_word_deals_aoe_damage_and_burn_on_impact() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var caster := FakeCaster.new()
	world.add_child(caster)
	var a := FakeEnemy.new()
	var b := FakeEnemy.new()
	var far := FakeEnemy.new()
	for e: FakeEnemy in [a, b, far]:
		e.add_to_group(&"enemies")
		world.add_child(e)
	a.global_position = Vector3(1.0, 0.0, 0.0)
	b.global_position = Vector3(2.2, 0.0, 0.5)
	far.global_position = Vector3(15.0, 0.0, 0.0)

	var state := ChakraWordState.new()
	var w: ChakraWordDef = ChakraWordMatcher.words_for_nature(ember, library)[0]
	assert_true(state.activate(w, ember, false))

	var res: Dictionary = ChakraWordEffects.on_attack_hit(state, 10.0, a, a.global_position, Vector3.RIGHT, caster, world)
	assert_true(res["triggered"])
	assert_gt(a.total_damage, 0.0)
	assert_gt(b.total_damage, 0.0, "Nearby enemy caught in Fire AoE")
	assert_true(b.statuses.has(StatusSet.BURNING))
	assert_eq(far.hits.size(), 0, "Far enemy untouched")


func test_water_chakra_word_spawns_morphing_cleave_and_heals_caster() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var caster := FakeCaster.new()
	world.add_child(caster)
	var front_a := FakeEnemy.new()
	var front_b := FakeEnemy.new()
	var behind := FakeEnemy.new()
	for e: FakeEnemy in [front_a, front_b, behind]:
		e.add_to_group(&"enemies")
		world.add_child(e)
	front_a.global_position = Vector3(1.5, 0.0, 0.0)
	front_b.global_position = Vector3(3.0, 0.0, 0.4)
	behind.global_position = Vector3(-3.0, 0.0, 0.0)

	var state := ChakraWordState.new()
	var w: ChakraWordDef = ChakraWordMatcher.words_for_nature(tide, library)[0]
	assert_true(state.activate(w, tide, true)) # Empowered

	var res: Dictionary = ChakraWordEffects.on_attack_hit(state, 12.0, front_a, front_a.global_position, Vector3.RIGHT, caster, world)
	assert_true(res["triggered"])
	assert_gt(front_a.total_damage, 0.0)
	assert_gt(front_b.total_damage, 0.0, "Water cylinder cleave hits enemies along forward sweep")
	assert_true(front_b.statuses.has(StatusSet.SOAKED))
	assert_eq(behind.hits.size(), 0)
	assert_gt(caster.healed_total, 0.0, "Water cleave heals caster based on damage dealt")

	var vfx_nodes: Array = world.get_children().filter(func(n: Node) -> bool: return n is WaterCleaveVFX)
	assert_eq(vfx_nodes.size(), 1, "Spawns morphing WaterCleaveVFX")


func test_lightning_chakra_word_boosts_speed_and_chains_arc() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var caster := FakeCaster.new()
	world.add_child(caster)
	var primary := FakeEnemy.new()
	var arc_target := FakeEnemy.new()
	for e: FakeEnemy in [primary, arc_target]:
		e.add_to_group(&"enemies")
		world.add_child(e)
	primary.global_position = Vector3(1.5, 0.0, 0.0)
	arc_target.global_position = Vector3(4.0, 0.0, 0.5)

	var state := ChakraWordState.new()
	var w: ChakraWordDef = ChakraWordMatcher.words_for_nature(spark, library)[0]
	assert_true(state.activate(w, spark, false))
	assert_gt(state.move_speed_multiplier(), 1.1)
	assert_gt(state.attack_speed_multiplier(), 1.1)

	ChakraWordEffects.on_attack_hit(state, 10.0, primary, primary.global_position, Vector3.RIGHT, caster, world)
	assert_gt(arc_target.total_damage, 0.0, "Lightning arcs to nearby enemy")
	assert_true(arc_target.statuses.has(StatusSet.STUNNED))


func test_earth_chakra_word_grants_durability_poise_and_knockback() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var player: PlayerController = preload("res://actors/player/player.tscn").instantiate() as PlayerController
	player.enable_player_input = false
	world.add_child(player)
	player.set_nature(stone)

	var w: ChakraWordDef = player.available_chakra_words()[0]
	assert_true(player.resolve_weave_result(_single(w.recipe)).is_match())
	assert_lt(player.chakra_word.damage_taken_multiplier(), 0.8)
	assert_true(player.chakra_word.has_poise_armor())

	var before_hp: float = player.health
	player.take_hit(Hit.make(20.0))
	assert_lt(before_hp - player.health, 15.0, "Earth durability reduces incoming damage")
	assert_eq(player.state, PlayerController.State.MOVE, "Earth poise resists hit-stun")

	var target := FakeEnemy.new()
	target.add_to_group(&"enemies")
	world.add_child(target)
	ChakraWordEffects.on_attack_hit(player.chakra_word, 10.0, target, target.global_position, Vector3.RIGHT, player, world)
	assert_gt(target.last_knockback.x, 5.0, "Earth adds heavy bonus knockback")


func test_wind_chakra_word_triggers_rapid_gust_and_stacks_bleed() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var caster := FakeCaster.new()
	world.add_child(caster)
	var target := FakeEnemy.new()
	target.add_to_group(&"enemies")
	world.add_child(target)
	target.global_position = Vector3(1.5, 0.0, 0.0)

	var state := ChakraWordState.new()
	var w: ChakraWordDef = ChakraWordMatcher.words_for_nature(gale, library)[0]
	assert_true(state.activate(w, gale, false))

	ChakraWordEffects.on_attack_hit(state, 10.0, target, target.global_position, Vector3.RIGHT, caster, world)
	assert_eq(target.statuses.stacks(StatusSet.BLEEDING), 1)
	# Advance physics frames so the spawned WindGustVFX delivers its rapid stacking ticks.
	await wait_physics_frames(35)
	assert_gt(target.statuses.stacks(StatusSet.BLEEDING), 1, "Rapid wind gust stacks bleed")
	assert_gt(target.hits.size(), 1)
