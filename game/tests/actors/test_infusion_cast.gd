extends GutTest
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
var player: PlayerController

func before_each() -> void:
	player = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)

func prepare() -> void:
	var weave := WeaveResult.new()
	weave.right = [Sign.LEFT, Sign.UP, Sign.RIGHT]
	player.resolve_weave_result(weave)

func test_prepare_is_free_cast_spends_once_and_activates_through_spawner() -> void:
	prepare()
	assert_eq(player.chakra_bar.current, 100.0)
	assert_false(player.infusion.is_active())
	var spawned: Array[JutsuCast] = []
	player.jutsu_spawner.jutsu_spawned.connect(func(_shape: Node3D, cast: JutsuCast) -> void: spawned.append(cast))
	assert_true(player.cast_prepared_jutsu())
	assert_eq(player.chakra_bar.current, 80.0)
	assert_true(player.infusion.is_active())
	assert_eq(spawned.size(), 1)
	assert_false(player.cast_prepared_jutsu())
	assert_eq(player.chakra_bar.current, 80.0)

func test_insufficient_chakra_keeps_readiness_and_existing_infusion() -> void:
	player.infusion.activate(player.nature, InfusionDef.new())
	player.infusion.advance(3.0)
	prepare()
	player.chakra_bar.spend(90.0)
	assert_false(player.cast_prepared_jutsu())
	assert_not_null(player.prepared_jutsu)
	assert_eq(player.chakra_bar.current, 10.0)
	assert_eq(player.infusion.remaining, 5.0)

func test_refresh_pays_again_without_stacking_and_reentrant_cast_is_rejected() -> void:
	prepare()
	var reentrant: Array[bool] = []
	player.chakra_bar.spent.connect(func(_amount: float) -> void: reentrant.append(player.cast_prepared_jutsu()))
	assert_true(player.cast_prepared_jutsu())
	player.infusion.advance(3.0)
	prepare()
	assert_true(player.cast_prepared_jutsu())
	assert_eq(player.chakra_bar.current, 60.0)
	assert_eq(player.infusion.remaining, 8.0)
	assert_eq(reentrant, [false, false])

func test_preparation_survives_combat_and_cannot_be_silently_overwritten() -> void:
	prepare()
	var original: JutsuDef = player.prepared_jutsu
	var wall_weave := WeaveResult.new()
	wall_weave.right = [Sign.DOWN, Sign.DOWN, Sign.LEFT]
	player.resolve_weave_result(wall_weave)
	assert_eq(player.prepared_jutsu, original)
	player.trigger_light_attack()
	assert_eq(player.prepared_jutsu, original)
	player.taijutsu.advance(player.taijutsu.current_move.startup + player.taijutsu.current_move.active + 0.001)
	assert_true(player.start_dash())
	assert_eq(player.prepared_jutsu, original)
	player.take_hit(Hit.make(1.0)) # dash invulnerability preserves readiness
	assert_eq(player.prepared_jutsu, original)
	player.is_dashing = false
	player.take_hit(Hit.make(1.0))
	assert_eq(player.prepared_jutsu, original)
	assert_false(player.cast_prepared_jutsu()) # hit stun is not a legal cast state

func test_death_clears_preparation_and_active_infusion() -> void:
	player.infusion.activate(player.nature, InfusionDef.new())
	prepare()
	player.take_hit(Hit.make(999.0))
	assert_null(player.prepared_jutsu)
	assert_false(player.infusion.is_active())

func test_invalid_shape_and_config_spend_nothing() -> void:
	prepare()
	player.prepared_jutsu = player.prepared_jutsu.duplicate() as JutsuDef
	player.carried_jutsu.append(player.prepared_jutsu)
	player.prepared_jutsu.shape_scene = null
	assert_false(player.cast_prepared_jutsu())
	assert_eq(player.chakra_bar.current, 100.0)
	player.prepared_jutsu.shape_scene = preload("res://jutsu/shapes/infusion.tscn")
	player.prepared_jutsu.infusion = InfusionDef.new()
	player.prepared_jutsu.infusion.duration = -1.0
	assert_false(player.cast_prepared_jutsu())
	assert_eq(player.chakra_bar.current, 100.0)

func test_recharge_continues_while_prepared_but_stops_while_weaving() -> void:
	prepare()
	player.chakra_bar.spend(50.0)
	player.chakra_bar.advance(1.0)
	assert_gt(player.chakra_bar.current, 50.0)
	player.chakra_bar.set_weaving(true)
	var before: float = player.chakra_bar.current
	player.chakra_bar.advance(1.0)
	assert_eq(player.chakra_bar.current, before)

func test_expired_and_uninfused_strikes_do_not_apply_nature_statuses() -> void:
	var enemy: Grunt = preload("res://actors/enemies/grunt.tscn").instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	var move: TaijutsuMove = player.taijutsu_style.moves[0]
	MeleeHitbox.deliver_move_hit(move, player.nature, enemy, Vector3.RIGHT, player, null, Vector3.ZERO, player.infusion)
	assert_false(enemy.has_status(StatusSet.BURNING))
	player.infusion.activate(player.nature, InfusionDef.new())
	MeleeHitbox.deliver_move_hit(move, player.nature, enemy, Vector3.RIGHT, player, null, Vector3.ZERO, player.infusion)
	assert_true(enemy.has_status(StatusSet.BURNING))

func test_preparation_locks_raw_weaving_and_clear_unlocks_it() -> void:
	prepare()
	assert_true(player.weave_input.input_locked)
	player.clear_preparation()
	assert_false(player.weave_input.input_locked)
	prepare()
	player.cast_prepared_jutsu()
	assert_false(player.weave_input.input_locked)

func test_infused_ground_patch_is_grounded_despite_elevated_hand_contact() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	var enemy: Grunt = preload("res://actors/enemies/grunt.tscn").instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	world.add_child(enemy)
	enemy.set_physics_process(false)
	var move: TaijutsuMove = preload("res://data/taijutsu/gentle_palm.tres").moves[0]
	player.infusion.activate(player.nature, InfusionDef.new())
	MeleeHitbox.deliver_move_hit(move, player.nature, enemy, Vector3.RIGHT, player, world, Vector3(0.2, 1.3, 0.4), player.infusion)
	var patches: Array[Node] = get_tree().get_nodes_in_group(&"ground_effects")
	assert_false(patches.is_empty())
	if not patches.is_empty():
		assert_almost_eq((patches.back() as Node3D).global_position.y, enemy.global_position.y, 0.0001)

func test_damage_interrupts_weave_without_stranding_chakra_pause() -> void:
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	assert_true(player.chakra_bar.weaving)
	player.take_hit(Hit.make(1.0))
	assert_eq(player.state, PlayerController.State.HIT_STUN)
	assert_false(player.chakra_bar.weaving)
	assert_true(player.weave_input.input_locked)
	assert_true(player._await_aim_neutral)
	player._set_state(PlayerController.State.MOVE)
	assert_false(player.weave_input.input_locked)
