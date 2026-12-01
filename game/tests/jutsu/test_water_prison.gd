extends GutTest
## T-092: Water Prison jutsu unit tests.
## Covers area trap at aim point for 3 s, EnemyControl tiers (weak full, elite x0.5, boss immune
## but still takes continuous after-effect ticks), Might/Reach power-word scaling, trapped lift
## presentation, and in-place hit reactions inside the sphere.

const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT_SCENE: PackedScene = preload("res://actors/enemies/grunt.tscn")
const WATER: Nature = preload("res://data/natures/water.tres")
const MIGHT: ChakraWordDef = preload("res://data/chakra_words/power_might.tres")
const REACH: ChakraWordDef = preload("res://data/chakra_words/power_reach.tres")

var player: PlayerController


func before_each() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	player.set_nature(WATER)
	add_child_autofree(player)


func _spawn_grunt(tier: EnemyDef.ReactionResistance, pos: Vector3, hp: float = 200.0) -> Grunt:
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


func test_traps_weak_elite_and_ticks_boss_as_after_effects() -> void:
	var aim_center := Vector3(0.0, 0.0, -3.2)
	var weak: Grunt = _spawn_grunt(EnemyDef.ReactionResistance.WEAK, aim_center + Vector3(-0.8, 0.0, 0.0))
	var elite: Grunt = _spawn_grunt(EnemyDef.ReactionResistance.ELITE, aim_center + Vector3(0.8, 0.0, 0.0))
	var boss: Grunt = _spawn_grunt(EnemyDef.ReactionResistance.BOSS, aim_center + Vector3(0.0, 0.0, 0.5))

	var spawned: Array[Node3D] = []
	player.jutsu_spawner.jutsu_spawned.connect(func(s: Node3D, _c: JutsuCast) -> void: spawned.append(s))
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(spawned.size(), 1)
	var prison: WaterPrisonShape = spawned[0] as WaterPrisonShape
	assert_not_null(prison)
	# T-113: the toroid rises, then its snap captures.
	assert_false(weak.control.is_trapped(), "Nothing is trapped before the snap")
	prison._physics_process(prison.capture_delay())
	assert_true(prison.is_captured())

	# Weak: full 3.0 s trap + lifted visual.
	assert_true(weak.control.is_trapped(), "Weak grunt must be trapped")
	assert_almost_eq(weak.control.trap_remaining, 3.0, 0.05)
	assert_gt(weak.visual.position.y, 0.35, "Trapped grunt must float inside the sphere")

	# Elite: x0.5 = 1.5 s trap.
	assert_true(elite.control.is_trapped(), "Elite grunt must be trapped at half duration")
	assert_almost_eq(elite.control.trap_remaining, 1.5, 0.05)

	# Boss: immune to trap, still receives continuous damage ticks.
	assert_false(boss.control.is_trapped(), "Boss must be immune to Water Prison trap")
	var boss_hp_after_cast: float = boss.health
	var weak_hp_after_cast: float = weak.health

	# Step 1.1 s (2 damage ticks at 0.5 s interval).
	for _i: int in range(11):
		prison._physics_process(0.1)
	assert_lt(boss.health, boss_hp_after_cast, "Boss must still take continuous after-effect ticks")
	assert_lt(weak.health, weak_hp_after_cast, "Trapped grunt takes continuous ticks")
	assert_eq(weak.stacks.count, 0, "After-effect ticks must never add enhancement stacks")


func test_trapped_enemy_plays_reactions_in_place_without_moving() -> void:
	var aim_center := Vector3(0.0, 0.0, -3.2)
	var weak: Grunt = _spawn_grunt(EnemyDef.ReactionResistance.WEAK, aim_center)
	var spawned: Array[Node3D] = []
	player.jutsu_spawner.jutsu_spawned.connect(func(s: Node3D, _c: JutsuCast) -> void: spawned.append(s))
	assert_true(player.cast_jutsu_slot(0))
	(spawned[0] as WaterPrisonShape)._physics_process((spawned[0] as WaterPrisonShape).capture_delay())
	assert_true(weak.control.is_trapped())

	var start_pos: Vector3 = weak.global_position
	var kick_hit: Dictionary = Hit.make(10.0, Vector3(0.0, 0.0, -8.0), [], player, Element.Kind.WATER,
		aim_center, Hit.HitClass.DIRECT, Hit.next_attack_id())
	kick_hit[Hit.REACTION] = Hit.Reaction.FLYBACK
	kick_hit[Hit.TRANSLATION] = 2.5
	weak.take_hit(kick_hit)

	# Step a few physics frames: enemy stays trapped and does NOT travel out of its sphere.
	for _i: int in range(10):
		weak._step_ai(0.02, 1.0)
	assert_true(weak.control.is_trapped(), "Hit reaction must not break trapped state")
	assert_almost_eq(weak.global_position.distance_to(start_pos), 0.0, 0.05,
		"Trapped enemy plays hit reactions in place with no travel")


func test_might_scales_tick_damage_and_reach_scales_radius() -> void:
	assert_true(player.chakra_word.activate(MIGHT, WATER))
	assert_true(player.chakra_word.activate(REACH, WATER))
	var expected_might: float = player.chakra_word.power_damage_multiplier()
	var expected_reach: float = player.chakra_word.power_range_multiplier()

	var spawned: Array[Node3D] = []
	player.jutsu_spawner.jutsu_spawned.connect(func(s: Node3D, _c: JutsuCast) -> void: spawned.append(s))
	assert_true(player.cast_jutsu_slot(0))
	var prison: WaterPrisonShape = spawned[0] as WaterPrisonShape
	assert_not_null(prison)
	assert_almost_eq(prison.effective_radius, prison.stats.size * expected_reach, 0.001,
		"Reach power word scales Water Prison capture radius")
	assert_almost_eq(prison.effective_tick_damage, prison.tick_damage * expected_might, 0.001,
		"Might power word scales Water Prison tick damage")
