extends GutTest
## T-086: Jutsu system scaffolding tests.
## Covers power-word scaling & use-up, nature-driven loadout, Channel state & cancel rules,
## Rush state invulnerability & no-target rule, HitClass.JUTSU + attack_id, and PlayerAnimator hooks.

const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")
const FIRE: Nature = preload("res://data/natures/fire.tres")
const WATER: Nature = preload("res://data/natures/water.tres")
const LIGHTNING: Nature = preload("res://data/natures/lightning.tres")
const STONE: Nature = preload("res://data/natures/stone.tres")
const MIGHT: ChakraWordDef = preload("res://data/chakra_words/power_might.tres")
const REACH: ChakraWordDef = preload("res://data/chakra_words/power_reach.tres")

var player: PlayerController


func before_each() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)


func test_nature_supplies_slot_one_and_wall_infusion_leave_loadout() -> void:
	player.set_nature(FIRE)
	assert_eq(player.carried_jutsu.size(), 1)
	assert_eq(player.carried_jutsu[0].id, &"furnace_breath")

	player.set_nature(WATER)
	assert_eq(player.carried_jutsu.size(), 1)
	assert_eq(player.carried_jutsu[0].id, &"water_prison")

	player.set_nature(LIGHTNING)
	assert_eq(player.carried_jutsu.size(), 1)
	assert_eq(player.carried_jutsu[0].id, &"storm_rush")

	# Stub natures (Stone, Gale) have no v0.5 jutsu yet.
	player.set_nature(STONE)
	assert_eq(player.carried_jutsu.size(), 0)

	# Legacy data stays loadable.
	assert_not_null(load("res://data/jutsu/wall.tres"))
	assert_not_null(load("res://data/jutsu/infusion.tres"))


func test_power_words_scale_instant_shape_and_are_used_up_on_cast() -> void:
	player.set_nature(WATER)
	assert_true(player.chakra_word.activate(MIGHT, WATER))
	assert_true(player.chakra_word.activate(REACH, WATER))
	assert_eq(player.chakra_word.power_word_count(), 2)

	var dummy := TrainingDummy.new()
	add_child_autofree(dummy)
	# Place dummy directly at cast center (WaterPrisonShape cast_distance * reach_scale along -Z).
	var expected_reach: float = player.chakra_word.power_range_multiplier()
	var expected_might: float = player.chakra_word.power_damage_multiplier()
	assert_gt(expected_might, 1.0)
	assert_gt(expected_reach, 1.0)
	dummy.global_position = Vector3(0.0, 0.0, -3.2 * expected_reach)

	var recorded_hits: Array[Dictionary] = []
	dummy.hit_taken.connect(func(h: Dictionary) -> void: recorded_hits.append(h))

	var spawned_shapes: Array[Node3D] = []
	var spawned_casts: Array[JutsuCast] = []
	player.jutsu_spawner.jutsu_spawned.connect(func(s: Node3D, c: JutsuCast) -> void:
		spawned_shapes.append(s)
		spawned_casts.append(c))

	assert_true(player.cast_jutsu_slot(0))
	assert_eq(player.chakra_word.power_word_count(), 0, "Both stored power words are used up on cast")
	assert_eq(player.animator.last_jutsu_hook, &"cast_start")
	assert_eq(spawned_casts.size(), 1)
	var cast: JutsuCast = spawned_casts[0]
	assert_eq(cast.power_words.size(), 2)
	assert_almost_eq(cast.damage_scale(), expected_might, 0.001)
	assert_almost_eq(cast.range_scale(), expected_reach, 0.001)

	var shape: WaterPrisonShape = spawned_shapes[0] as WaterPrisonShape
	assert_not_null(shape)
	assert_almost_eq(shape.effective_radius, cast.stats().size * expected_reach, 0.001)
	assert_almost_eq(shape.effective_damage, cast.stats().damage * expected_might, 0.001)
	shape._physics_process(shape.capture_delay()) # T-113: the snap delivers the trapping hit.

	# Hit delivered by the shape must be HitClass.JUTSU with the cast's attack_id and scaled damage.
	assert_eq(recorded_hits.size(), 1)
	assert_eq(Hit.class_of(recorded_hits[0]), Hit.HitClass.JUTSU)
	assert_eq(Hit.attack_id_of(recorded_hits[0]), cast.attack_id)
	assert_gt(cast.attack_id, 0)
	assert_almost_eq(Hit.damage_of(recorded_hits[0]), cast.stats().damage * expected_might, 0.001)


func test_channel_state_walks_with_capped_turn_blocks_offense_and_cancels_on_dash_or_hit_stun() -> void:
	player.set_nature(FIRE)
	player.facing = Vector3.FORWARD
	var chakra_before: float = player.chakra_bar.current
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(player.state, PlayerController.State.CHANNEL)
	assert_eq(player.animator.last_jutsu_hook, &"channel_loop")
	var chakra_after_cast: float = player.chakra_bar.current
	assert_lt(chakra_after_cast, chakra_before)

	# No attacking, weaving, or casting while channelling.
	assert_false(player.trigger_light_attack(), "Cannot attack while channelling")
	assert_false(player.cast_jutsu_slot(0), "Cannot cast again while channelling")
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	assert_eq(player.state, PlayerController.State.CHANNEL, "Cannot weave while channelling")

	# Turning toward RIGHT is capped by channel_turn_rate * delta.
	player.enable_player_input = true
	Input.action_press(&"move_right")
	var start_pos: Vector3 = player.global_position
	var dt: float = 0.05
	player.step_simulation(dt, false)
	Input.action_release(&"move_right")
	player.enable_player_input = false
	var turned_angle: float = Vector3.FORWARD.angle_to(player.facing)
	var max_angle: float = player.carried_jutsu[0].channel_turn_rate * dt + 0.01
	assert_lte(turned_angle, max_angle, "Channel turn rate must be capped")
	assert_gt(turned_angle, 0.01, "Channel must still turn toward heading")
	assert_gt(player.global_position.distance_to(start_pos), 0.0, "Player keeps walking while channelling")

	# Dash cancels channel and chakra stays spent.
	var shape_ref: FurnaceBreathShape = player._channel_shape as FurnaceBreathShape
	assert_not_null(shape_ref)
	assert_true(player.start_dash(), "Dash must cancel channel")
	assert_eq(player.state, PlayerController.State.DASH)
	assert_true(shape_ref.cancelled, "Channel shape must be notified on dash cancel")
	assert_almost_eq(player.chakra_bar.current, chakra_after_cast, 0.5, "Chakra stays spent after cancel")

	# Reset to test hit-stun cancel.
	player.is_dashing = false
	player._cooldown_remaining = 0.0
	player._set_state(PlayerController.State.MOVE)
	assert_true(player.cast_jutsu_slot(0))
	assert_eq(player.state, PlayerController.State.CHANNEL)
	var shape_ref2: FurnaceBreathShape = player._channel_shape as FurnaceBreathShape
	player.take_hit(Hit.make(5.0))
	assert_eq(player.state, PlayerController.State.HIT_STUN, "Hit-stun must end channel")
	assert_true(shape_ref2.cancelled, "Channel shape must be cancelled on hit-stun")


func test_rush_no_target_rule_spends_nothing_and_keeps_power_words() -> void:
	player.set_nature(LIGHTNING)
	assert_true(player.chakra_word.activate(MIGHT, LIGHTNING))
	var chakra_before: float = player.chakra_bar.current

	# No enemies in range -> press does nothing, spends no chakra, keeps power words.
	assert_false(player.cast_jutsu_slot(0), "Rush must fail with no enemy in range")
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_almost_eq(player.chakra_bar.current, chakra_before, 0.001, "No chakra spent on failed rush")
	assert_eq(player.chakra_word.power_word_count(), 1, "Power words stay stored on failed rush")


func test_rush_is_invulnerable_uncancellable_drives_position_and_uses_jutsu_hit_class() -> void:
	player.set_nature(LIGHTNING)
	var dummy := TrainingDummy.new()
	add_child_autofree(dummy)
	dummy.global_position = Vector3(0.0, 0.0, -5.0)
	var hits: Array[Dictionary] = []
	dummy.hit_taken.connect(func(h: Dictionary) -> void: hits.append(h))

	assert_true(player.cast_jutsu_slot(0))
	assert_eq(player.state, PlayerController.State.RUSH)
	assert_eq(player.animator.last_jutsu_hook, &"rush")
	assert_true(player.is_invulnerable(), "Player must be invulnerable during Rush")

	# Uncancellable: dash, attack, weave, and incoming hits all fail/ignored.
	assert_false(player.start_dash(), "Dash cannot cancel Rush")
	assert_false(player.trigger_light_attack(), "Attack cannot cancel Rush")
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	assert_eq(player.state, PlayerController.State.RUSH, "Weave cannot cancel Rush")
	var hp_before: float = player.health
	player.take_hit(Hit.make(25.0))
	assert_eq(player.health, hp_before, "Rush invulnerability must ignore incoming damage")
	assert_eq(player.state, PlayerController.State.RUSH, "Incoming hit cannot stun Rush")

	# Step the rush shape to completion: it moves the player to the dummy and delivers a JUTSU hit.
	var rush_shape: StormRushShape = player._rush_shape as StormRushShape
	assert_not_null(rush_shape)
	for _i: int in range(20):
		if is_instance_valid(rush_shape) and not rush_shape._done:
			rush_shape._physics_process(0.02)
		player.step_simulation(0.02, false)

	assert_eq(player.state, PlayerController.State.MOVE, "Player returns to Move when rush finishes")
	assert_almost_eq(player.global_position.z, dummy.global_position.z, 0.1, "Rush shape drove player to target")
	assert_eq(hits.size(), 1, "Rush delivered contact hit to target")
	assert_eq(Hit.class_of(hits[0]), Hit.HitClass.JUTSU)
	assert_gt(Hit.attack_id_of(hits[0]), 0)
