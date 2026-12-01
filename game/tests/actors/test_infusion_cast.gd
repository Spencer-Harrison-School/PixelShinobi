extends GutTest
## Static-button Martial Infusion casting and Chakra Word weaving tests (T-072).

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
var player: PlayerController


func before_each() -> void:
	player = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	# Wall and Martial Infusion left the default v0.5 loadout (T-086); equip them explicitly for legacy tests.
	player.set_carried_jutsu([
		preload("res://data/jutsu/wall.tres"),
		preload("res://data/jutsu/infusion.tres"),
	])


func test_static_slot_infusion_spends_chakra_once_and_activates_through_spawner() -> void:
	assert_eq(player.chakra_bar.current, 100.0)
	assert_false(player.infusion.is_active())
	var spawned: Array[JutsuCast] = []
	player.jutsu_spawner.jutsu_spawned.connect(func(_shape: Node3D, cast: JutsuCast) -> void: spawned.append(cast))
	assert_true(player.cast_jutsu_slot(1))
	assert_eq(player.chakra_bar.current, 80.0)
	assert_true(player.infusion.is_active())
	assert_eq(spawned.size(), 1)


func test_insufficient_chakra_rejects_cast_and_preserves_existing_infusion() -> void:
	player.infusion.activate(player.nature, InfusionDef.new())
	player.infusion.advance(3.0)
	player.chakra_bar.spend(90.0)
	assert_false(player.cast_jutsu_slot(1))
	assert_eq(player.chakra_bar.current, 10.0)
	assert_eq(player.infusion.remaining, 5.0)


func test_refresh_pays_again_without_stacking_and_reentrant_cast_is_rejected() -> void:
	var reentrant: Array[bool] = []
	player.chakra_bar.spent.connect(func(_amount: float) -> void: reentrant.append(player.cast_jutsu_slot(1)))
	assert_true(player.cast_jutsu_slot(1))
	player.infusion.advance(3.0)
	assert_true(player.cast_jutsu_slot(1))
	assert_eq(player.chakra_bar.current, 60.0)
	assert_eq(player.infusion.remaining, 8.0)
	assert_eq(reentrant, [false, false])


func test_invalid_states_block_static_jutsu_cast() -> void:
	assert_true(player.start_dash())
	assert_false(player.cast_jutsu_slot(1), "DASH blocks jutsu cast")
	player.is_dashing = false
	player.take_hit(Hit.make(1.0))
	assert_eq(player.state, PlayerController.State.HIT_STUN)
	assert_false(player.cast_jutsu_slot(1), "HIT_STUN blocks jutsu cast")


func test_death_clears_active_infusion_and_chakra_word() -> void:
	player.infusion.activate(player.nature, InfusionDef.new())
	var w := WeaveResult.new()
	w.right = player.available_chakra_words()[0].recipe.duplicate()
	assert_true(player.resolve_weave_result(w).is_match())
	assert_true(player.chakra_word.is_active())
	player.take_hit(Hit.make(999.0))
	assert_false(player.infusion.is_active())
	assert_false(player.chakra_word.is_active())


func test_invalid_shape_and_config_spend_nothing() -> void:
	var bad: JutsuDef = player.carried_jutsu[1].duplicate() as JutsuDef
	bad.shape_scene = null
	player.carried_jutsu[1] = bad
	assert_false(player.cast_jutsu_slot(1))
	assert_eq(player.chakra_bar.current, 100.0)
	bad.shape_scene = preload("res://jutsu/shapes/infusion.tscn")
	bad.infusion = InfusionDef.new()
	bad.infusion.duration = -1.0
	assert_false(player.cast_jutsu_slot(1))
	assert_eq(player.chakra_bar.current, 100.0)


func test_recharge_stops_while_weaving_and_resumes_after_chakra_word() -> void:
	player.chakra_bar.spend(50.0)
	player.chakra_bar.set_weaving(true)
	var before: float = player.chakra_bar.current
	player.chakra_bar.advance(1.0)
	assert_eq(player.chakra_bar.current, before)
	var w := WeaveResult.new()
	w.right = player.available_chakra_words()[0].recipe.duplicate()
	assert_true(player.resolve_weave_result(w).is_match())
	assert_false(player.chakra_bar.weaving)
	player.chakra_bar.advance(1.0)
	assert_gt(player.chakra_bar.current, before)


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
	player._set_state(PlayerController.State.MOVE)
	assert_false(player.weave_input.input_locked)
