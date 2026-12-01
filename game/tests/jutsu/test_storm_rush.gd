extends GutTest
## T-093: Storm Rush jutsu unit tests.
## Covers nearest-unvisited-neighbor chaining (up to 6 targets), invulnerable/uncancellable rush,
## contact JUTSU hits + contact pose holds, delayed AFTER_EFFECT aftershocks stunning for 3 s
## through EnemyControl (including elite x0.5 & boss immunity), ending at the last enemy,
## and Might/Reach power-word scaling.

const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT_SCENE: PackedScene = preload("res://actors/enemies/grunt.tscn")
const LIGHTNING: Nature = preload("res://data/natures/lightning.tres")
const MIGHT: ChakraWordDef = preload("res://data/chakra_words/power_might.tres")
const REACH: ChakraWordDef = preload("res://data/chakra_words/power_reach.tres")

var player: PlayerController


func before_each() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	player.set_nature(LIGHTNING)
	add_child_autofree(player)


func _spawn_grunt(pos: Vector3, tier: EnemyDef.ReactionResistance = EnemyDef.ReactionResistance.WEAK, hp: float = 200.0) -> Grunt:
	var g: Grunt = GRUNT_SCENE.instantiate() as Grunt
	var def: EnemyDef = (load("res://data/enemies/grunt.tres") as EnemyDef).duplicate()
	def.reaction_resistance = tier
	def.max_health = hp
	g.definition = def
	g.ai_enabled = false
	g.add_to_group(&"enemies")
	add_child_autofree(g)
	g.global_position = pos
	return g


func test_zips_through_up_to_six_enemies_stuns_via_aftershock_and_ends_at_last() -> void:
	var grunts: Array[Grunt] = []
	for i: int in range(7):
		grunts.append(_spawn_grunt(Vector3(0.0, 0.0, -2.0 - float(i) * 1.4)))

	assert_true(player.cast_jutsu_slot(0))
	assert_eq(player.state, PlayerController.State.RUSH)
	var rush: StormRushShape = player._rush_shape as StormRushShape
	assert_not_null(rush)
	assert_eq(rush.targets.size(), 6, "Storm Rush caps at max_targets (6)")

	# Step until the rush finishes and all aftershocks fire.
	for _i: int in range(80):
		if is_instance_valid(rush):
			rush._physics_process(0.025)
		player.step_simulation(0.025, false)

	assert_eq(player.state, PlayerController.State.MOVE, "Player returns to Move after Storm Rush")
	assert_eq(rush.hit_targets.size(), 6, "All 6 targets receive contact hits")
	assert_eq(rush.aftershocks_fired, 6, "All 6 targets receive delayed aftershock strikes")
	assert_almost_eq(player.global_position.z, grunts[5].global_position.z, 0.15,
		"Player ends where the last (6th) enemy was")
	assert_true(grunts[0].control.is_stunned(), "Aftershock stuns weak enemies via EnemyControl")
	assert_gt(grunts[5].control.stun_remaining, 2.5, "Aftershock stun is ~3.0 s on weak enemies")
	assert_eq(grunts[6].health, 200.0, "7th enemy beyond max_targets is untouched")


func test_aftershock_respects_elite_and_boss_control_resistance() -> void:
	var elite: Grunt = _spawn_grunt(Vector3(0.0, 0.0, -2.5), EnemyDef.ReactionResistance.ELITE)
	var boss: Grunt = _spawn_grunt(Vector3(0.0, 0.0, -4.5), EnemyDef.ReactionResistance.BOSS)

	assert_true(player.cast_jutsu_slot(0))
	var rush: StormRushShape = player._rush_shape as StormRushShape
	for _i: int in range(50):
		if is_instance_valid(rush):
			rush._physics_process(0.025)
		player.step_simulation(0.025, false)

	assert_true(elite.control.is_stunned(), "Elite is stunned by aftershock at half duration")
	assert_lte(elite.control.stun_remaining, 1.55)
	assert_false(boss.control.is_stunned(), "Boss is immune to aftershock stun")


func test_might_scales_damage_and_reach_scales_jump_range() -> void:
	var far_grunt: Grunt = _spawn_grunt(Vector3(0.0, 0.0, -9.5)) # beyond base 8.0 m, inside Reach-scaled range
	assert_false(player.cast_jutsu_slot(0), "Without Reach, 9.5 m target is out of base 8.0 m range")

	assert_true(player.chakra_word.activate(MIGHT, LIGHTNING))
	assert_true(player.chakra_word.activate(REACH, LIGHTNING))
	var expected_might: float = player.chakra_word.power_damage_multiplier()
	var expected_reach: float = player.chakra_word.power_range_multiplier()

	assert_true(player.cast_jutsu_slot(0), "With Reach, 9.5 m target is now in range")
	var rush: StormRushShape = player._rush_shape as StormRushShape
	assert_not_null(rush)
	assert_almost_eq(rush.effective_range, rush.cast.jutsu.rush_range * expected_reach, 0.001)
	assert_almost_eq(rush.effective_damage, rush.stats.damage * expected_might, 0.001)
	assert_almost_eq(rush.effective_aftershock_damage, rush.aftershock_damage * expected_might, 0.001)
	assert_true(rush.targets.has(far_grunt))
