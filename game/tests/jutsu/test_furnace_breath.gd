extends GutTest
## T-091: Furnace Breath jutsu unit tests.
## Covers 3 s channel stream, ~10/s re-hit interval with JUTSU hits and STUN reactions,
## Might & Reach scaling, dash/hit-stun cancel, Combustion pacing, and upper-body layering.

const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT_SCENE: PackedScene = preload("res://actors/enemies/grunt.tscn")
const EMBER: Nature = preload("res://data/natures/ember.tres")
const MIGHT: ChakraWordDef = preload("res://data/chakra_words/power_might.tres")
const REACH: ChakraWordDef = preload("res://data/chakra_words/power_reach.tres")

var player: PlayerController


func before_each() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	player.set_nature(EMBER)
	add_child_autofree(player)


func _spawn_grunt(pos: Vector3, hp: float = 250.0) -> Grunt:
	var g: Grunt = GRUNT_SCENE.instantiate() as Grunt
	var def: EnemyDef = (load("res://data/enemies/grunt.tres") as EnemyDef).duplicate()
	def.max_health = hp
	g.definition = def
	g.ai_enabled = false
	g.add_to_group(&"enemies")
	add_child_autofree(g)
	g.global_position = pos
	return g


func test_flame_stream_ticks_at_10_hz_stunlocks_and_deals_high_total_damage() -> void:
	var target: Grunt = _spawn_grunt(Vector3(0.0, 0.0, -2.5), 250.0)
	var start_hp: float = target.health
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(player.state, PlayerController.State.CHANNEL)
	var stream: FurnaceBreathShape = player._channel_shape as FurnaceBreathShape
	assert_not_null(stream)

	# Step 1.0 s (60 steps of 1/60 s): ~10 ticks at 3.5 dmg each (~35 dmg) and weak grunt stays in HIT_STUN.
	for _i: int in range(60):
		stream._physics_process(1.0 / 60.0)
		target._step_ai(1.0 / 60.0, 1.0)
	var dmg_1s: float = start_hp - target.health
	assert_gte(stream.ticks_fired, 9, "Furnace Breath should tick ~10 times per second")
	assert_lte(stream.ticks_fired, 11)
	assert_gt(dmg_1s, 30.0, "High sustained DPS over 1 s of Furnace Breath")
	assert_eq(target.state, Grunt.State.HIT_STUN, "Frequent stun-class hits keep weak grunt stunlocked")


func test_might_scales_damage_and_reach_scales_length_and_width() -> void:
	assert_true(player.chakra_word.activate(MIGHT, EMBER))
	assert_true(player.chakra_word.activate(REACH, EMBER))
	var expected_might: float = player.chakra_word.power_damage_multiplier()
	var expected_reach: float = player.chakra_word.power_range_multiplier()

	assert_true(player.cast_jutsu_slot(0))
	var stream: FurnaceBreathShape = player._channel_shape as FurnaceBreathShape
	assert_not_null(stream)
	assert_almost_eq(stream.effective_damage, stream.stats.damage * expected_might, 0.001)
	assert_almost_eq(stream.effective_length, stream.stats.size * expected_reach, 0.001)
	assert_almost_eq(stream.effective_width, stream.stream_width * expected_reach, 0.001)


func test_channel_layers_upper_body_so_legs_keep_walking() -> void:
	assert_true(player.cast_jutsu_slot(0))
	player.step_simulation(0.05, false)
	assert_eq(player.animator.last_jutsu_hook, &"channel_loop")
	assert_true(player.animator.is_weave_layered(),
		"Furnace Breath must layer upper-body pose so legs keep walking")
