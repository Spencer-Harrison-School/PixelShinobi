extends GutTest
## Unit + integration tests for T-084 Weaving v0.5:
## - Enhancement words (Fire/Water/Lightning, 30 s) and generic power words (Might, Reach)
## - Pure ChakraWordMatcher (nature filtering + generic power words, recipe uniqueness, no twin weave)
## - Pure 3-slot ChakraWordState (1 enhancement + 2 power words, FIFO replacement, consume, clear, doubling + cap)
## - Player integration (0 chakra weave cost, exported fizzle cost, cast consumption, death/nature clear, old buffs gone)
## - CombatHUD enhancement timer + power-word slot display

const ENHANCEMENT_PATHS: Array[String] = [
	"res://data/chakra_words/ember_detonation.tres",
	"res://data/chakra_words/tide_abyssal_cleave.tres",
	"res://data/chakra_words/spark_volt_velocity.tres",
]
const POWER_WORD_PATHS: Array[String] = [
	"res://data/chakra_words/power_might.tres",
	"res://data/chakra_words/power_reach.tres",
]
const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/combat_hud.tscn")

var library: Array[ChakraWordDef] = []
var might: ChakraWordDef
var reach: ChakraWordDef
var ember: Nature
var tide: Nature
var spark: Nature


func before_all() -> void:
	library.clear()
	for path: String in ENHANCEMENT_PATHS + POWER_WORD_PATHS:
		var w: ChakraWordDef = load(path) as ChakraWordDef
		if w != null:
			library.append(w)
	might = load("res://data/chakra_words/power_might.tres") as ChakraWordDef
	reach = load("res://data/chakra_words/power_reach.tres") as ChakraWordDef
	ember = load("res://data/natures/ember.tres") as Nature
	tide = load("res://data/natures/tide.tres") as Nature
	spark = load("res://data/natures/spark.tres") as Nature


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


func test_enhancement_and_power_word_resources_load_with_unique_recipes() -> void:
	assert_eq(library.size(), 5)
	var keys: Dictionary[String, StringName] = {}
	for w: ChakraWordDef in library:
		assert_true(w.is_valid(), "Word %s must be valid" % w.id)
		var k: String = ChakraWordMatcher.recipe_key(w)
		assert_false(keys.has(k), "Duplicate recipe %s on %s" % [k, w.id])
		keys[k] = w.id

	# Enhancement recipes match v0.5 spec and last 30 s.
	var fire_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(ember, library)[0]
	var water_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(tide, library)[0]
	var lightning_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(spark, library)[0]
	assert_eq(fire_word.recipe, [Sign.UP, Sign.RIGHT, Sign.UP])
	assert_eq(water_word.recipe, [Sign.LEFT, Sign.DOWN, Sign.RIGHT])
	assert_eq(lightning_word.recipe, [Sign.RIGHT, Sign.UP, Sign.RIGHT])
	assert_almost_eq(fire_word.duration, 30.0, 0.001)
	assert_almost_eq(water_word.duration, 30.0, 0.001)
	assert_almost_eq(lightning_word.duration, 30.0, 0.001)

	# Generic power words Might (↓ ↓ ↑) and Reach (← → ←).
	assert_true(might.is_power_word())
	assert_eq(might.recipe, [Sign.DOWN, Sign.DOWN, Sign.UP])
	assert_gt(might.damage_multiplier, 1.0)
	assert_almost_eq(might.range_multiplier, 1.0, 0.001)

	assert_true(reach.is_power_word())
	assert_eq(reach.recipe, [Sign.LEFT, Sign.RIGHT, Sign.LEFT])
	assert_almost_eq(reach.damage_multiplier, 1.0, 0.001)
	assert_gt(reach.range_multiplier, 1.0)


func test_matcher_exposes_nature_enhancement_plus_generic_power_words_and_rejects_twin() -> void:
	var ember_words: Array[ChakraWordDef] = ChakraWordMatcher.words_for_nature(ember, library)
	assert_eq(ember_words.size(), 3, "1 enhancement + 2 generic power words")
	assert_true(ember_words[0].is_enhancement())

	# Empty weave -> NONE.
	assert_eq(ChakraWordMatcher.match_weave(WeaveResult.new(), ember_words).outcome, ChakraWordMatcher.Outcome.NONE)

	# Matching enhancement and power words.
	var r_enh: ChakraWordMatcher.Result = ChakraWordMatcher.match_weave(_single(ember_words[0].recipe), ember_words)
	assert_true(r_enh.is_match())
	assert_eq(r_enh.word, ember_words[0])
	assert_false(r_enh.empowered)

	var r_might: ChakraWordMatcher.Result = ChakraWordMatcher.match_weave(_single(might.recipe), ember_words)
	assert_true(r_might.is_match())
	assert_eq(r_might.word, might)

	var r_reach: ChakraWordMatcher.Result = ChakraWordMatcher.match_weave(_single(reach.recipe), ember_words)
	assert_true(r_reach.is_match())
	assert_eq(r_reach.word, reach)

	# Twin weave is retired and never matches.
	assert_false(ChakraWordMatcher.match_weave(_twin([Sign.DOWN, Sign.LEFT], ember_words[0].recipe), ember_words).is_match())

	# Another nature's enhancement recipe fizzles.
	var tide_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(tide, library)[0]
	assert_true(ChakraWordMatcher.match_weave(_single(tide_word.recipe), ember_words).is_fizzle())


func test_three_word_slots_enhancement_timer_refresh_and_power_word_fifo() -> void:
	var state := ChakraWordState.new()
	var fire_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(ember, library)[0]

	# Enhancement activates for 30 s and refreshes on re-weave.
	assert_true(state.activate(fire_word, ember))
	assert_true(state.is_active())
	assert_almost_eq(state.remaining, 30.0, 0.001)
	state.advance(12.0)
	assert_almost_eq(state.remaining, 18.0, 0.001)
	assert_true(state.activate(fire_word, ember))
	assert_almost_eq(state.remaining, 30.0, 0.001, "Re-weaving enhancement refreshes the 30 s timer")

	# Two power-word slots; third replaces the oldest (FIFO).
	assert_true(state.activate(might, ember))
	assert_true(state.activate(reach, ember))
	assert_eq(state.power_words(), [might, reach])

	assert_true(state.activate(might, ember))
	assert_eq(state.power_words(), [reach, might], "New power word replaces oldest when both slots are full")

	# Power words persist when the enhancement expires.
	var expired_words: Array[ChakraWordDef] = []
	state.expired.connect(func(w: ChakraWordDef) -> void: expired_words.append(w))
	state.advance(31.0)
	assert_false(state.is_active())
	assert_eq(expired_words, [fire_word])
	assert_eq(state.power_words(), [reach, might], "Power words do not expire on a timer")

	# Re-activate enhancement, then consume power words: enhancement remains active.
	assert_true(state.activate(fire_word, ember))
	var consumed: Array[ChakraWordDef] = state.consume_power_words()
	assert_eq(consumed, [reach, might])
	assert_eq(state.power_word_count(), 0)
	assert_true(state.is_active(), "Consuming power words keeps the enhancement active")

	# clear() wipes both enhancement and power words.
	assert_true(state.activate(might, ember))
	state.clear()
	assert_false(state.is_active())
	assert_eq(state.power_word_count(), 0)


func test_power_word_doubling_and_exported_cap() -> void:
	var state := ChakraWordState.new()

	# Empty slots -> 1.0x.
	assert_almost_eq(state.power_damage_multiplier(), 1.0, 0.001)
	assert_almost_eq(state.power_range_multiplier(), 1.0, 0.001)

	# 1x Might -> 1.25x damage, 1.0x range.
	state.activate(might, ember)
	assert_almost_eq(state.power_damage_multiplier(), 1.25, 0.001)
	assert_almost_eq(state.power_range_multiplier(), 1.0, 0.001)

	# 2x Might -> doubled bonus (+0.50 = 1.50x).
	state.activate(might, ember)
	assert_almost_eq(state.power_damage_multiplier(), 1.50, 0.001)

	# 1x Might + 1x Reach -> both apply.
	state.activate(reach, ember)
	assert_almost_eq(state.power_damage_multiplier(), 1.25, 0.001)
	assert_almost_eq(state.power_range_multiplier(), 1.25, 0.001)

	# 2x Reach -> doubled bonus (+0.50 = 1.50x).
	state.activate(reach, ember)
	assert_almost_eq(state.power_damage_multiplier(), 1.0, 0.001)
	assert_almost_eq(state.power_range_multiplier(), 1.50, 0.001)

	# Custom word cap clamps doubled strength.
	var strong := ChakraWordDef.new()
	strong.id = &"test_strong"
	strong.word_kind = ChakraWordDef.WordKind.POWER
	strong.recipe = [Sign.UP]
	strong.damage_multiplier = 1.4
	strong.max_damage_multiplier = 1.6
	state.clear()
	state.activate(strong, ember)
	assert_almost_eq(state.power_damage_multiplier(), 1.4, 0.001)
	state.activate(strong, ember)
	assert_almost_eq(state.power_damage_multiplier(), 1.6, 0.001, "Word max_damage_multiplier caps doubled strength")

	# State-level exported cap also clamps.
	state.max_power_word_multiplier = 1.35
	assert_almost_eq(state.power_damage_multiplier(), 1.35, 0.001, "State max_power_word_multiplier caps strength")


func test_player_weaving_costs_no_chakra_fizzle_uses_export_cast_consumes_and_clear_on_death_or_nature() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var player: PlayerController = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	world.add_child(player)
	player.set_nature(ember)

	# Weaving enhancement and power words costs 0 chakra.
	var chakra_before: float = player.chakra_bar.current
	var fire_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(ember, player.chakra_word_library)[0]
	assert_true(player.resolve_weave_result(_single(fire_word.recipe)).is_match())
	assert_true(player.resolve_weave_result(_single(might.recipe)).is_match())
	assert_true(player.resolve_weave_result(_single(reach.recipe)).is_match())
	assert_almost_eq(player.chakra_bar.current, chakra_before, 0.001, "Weaving costs no chakra")
	assert_true(player.chakra_word.is_active())
	assert_eq(player.chakra_word.power_words(), [might, reach])

	# Exported weave_fizzle_cost = 0 makes fizzles free.
	player.weave_fizzle_cost = 0.0
	assert_true(player.resolve_weave_result(_single([Sign.LEFT])).is_fizzle())
	assert_almost_eq(player.chakra_bar.current, chakra_before, 0.001, "Zero fizzle cost spends nothing")

	# Casting a jutsu attaches and consumes both power words while keeping enhancement active.
	var captured_casts: Array[JutsuCast] = []
	player.jutsu_cast_succeeded.connect(func(_j: JutsuDef, c: JutsuCast) -> void: captured_casts.append(c))
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(captured_casts.size(), 1)
	assert_eq(captured_casts[0].power_words, [might, reach])
	assert_almost_eq(captured_casts[0].power_damage_multiplier, 1.25, 0.001)
	assert_almost_eq(captured_casts[0].power_range_multiplier, 1.25, 0.001)
	assert_eq(player.chakra_word.power_word_count(), 0, "Jutsu cast consumes both power words")
	assert_true(player.chakra_word.is_active(), "Enhancement stays active after jutsu cast")

	# Failed cast (insufficient chakra) preserves stored power words.
	assert_true(player.resolve_weave_result(_single(might.recipe)).is_match())
	player.chakra_bar.spend(player.chakra_bar.current)
	assert_false(player.cast_jutsu_slot(0))
	assert_eq(player.chakra_word.power_words(), [might], "Failed cast does not consume power words")

	# Nature change clears enhancement and power words.
	player.set_nature(tide)
	assert_false(player.chakra_word.is_active())
	assert_eq(player.chakra_word.power_word_count(), 0)

	# Death clears enhancement and power words.
	var water_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(tide, player.chakra_word_library)[0]
	assert_true(player.resolve_weave_result(_single(water_word.recipe)).is_match())
	assert_true(player.resolve_weave_result(_single(reach.recipe)).is_match())
	player.take_hit(Hit.make(999.0))
	assert_eq(player.state, PlayerController.State.DEAD)
	assert_false(player.chakra_word.is_active())
	assert_eq(player.chakra_word.power_word_count(), 0)


func test_old_chakra_word_effects_are_retired() -> void:
	var state := ChakraWordState.new()
	var fire_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(ember, library)[0]
	state.activate(fire_word, ember)
	var res: Dictionary = ChakraWordEffects.on_attack_hit(state, 10.0, null, Vector3.ZERO, Vector3.RIGHT, null, null)
	assert_false(res["triggered"], "Old v0.4 ChakraWordEffects no longer apply")


func test_combat_hud_displays_enhancement_timer_and_two_power_words() -> void:
	var hud: CombatHUD = HUD_SCENE.instantiate() as CombatHUD
	add_child_autofree(hud)
	var fire_word: ChakraWordDef = ChakraWordMatcher.words_for_nature(ember, library)[0]
	hud.on_nature_changed(ember)
	hud.on_available_chakra_words_changed(ChakraWordMatcher.words_for_nature(ember, library))

	assert_true(hud.enhancement_slot_text().contains("—"))
	assert_eq(hud.power_word_slot_names().size(), 0)

	hud.on_chakra_word_changed(fire_word, false, 24.5, 30.0)
	hud.on_power_words_changed([might, reach])
	assert_true(hud.enhancement_slot_text().contains("COMBUSTION"))
	assert_true(hud.enhancement_slot_text().contains("24.5s"))
	assert_eq(hud.power_word_slot_names(), ["Might", "Reach"])

	hud.on_power_words_changed([])
	assert_eq(hud.power_word_slot_names().size(), 0)
