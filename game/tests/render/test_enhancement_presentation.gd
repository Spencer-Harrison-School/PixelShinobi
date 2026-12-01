extends GutTest
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
var player: PlayerController

func before_each() -> void:
	player = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_physics_process(false)
	player.transformation.set_process(false)

func _word() -> ChakraWordDef:
	for word: ChakraWordDef in player.available_chakra_words():
		if word.is_enhancement():
			return word
	return null

func test_each_nature_transforms_and_expires_without_replacing_rig() -> void:
	var model: Node3D = player.shinobi_model
	for id: String in ["fire", "water", "lightning"]:
		var nature: Nature = load("res://data/natures/%s.tres" % id) as Nature
		player.set_nature(nature)
		assert_eq(player.nature_renderer.nature.id, &"baseline")
		assert_true(player.chakra_word.activate(_word(), nature))
		assert_eq(player.nature_renderer.nature.id, &"baseline", "Swap waits for smoke coverage")
		player.transformation.advance(0.1)
		assert_same(player.nature_renderer.nature, nature)
		for binding: Dictionary in player.nature_renderer._slot_bindings:
			var instance: MeshInstance3D = binding["mesh_instance"] as MeshInstance3D
			assert_same(instance.get_surface_override_material(int(binding["surface"])), player.nature_renderer.get_slot_material(String(binding["slot"])), "Rebound rig actually displays the nature material")
		assert_same(player.shinobi_model, model, "Rig and attachments are retained")
		player.chakra_word.advance(31.0)
		player.transformation.advance(0.1)
		assert_eq(player.nature_renderer.nature.id, &"baseline")

func test_refresh_has_no_extra_puff_and_nature_reset_cancels_pending_swap() -> void:
	player.chakra_word.activate(_word(), player.nature)
	var count: int = player.transformation.transformation_count
	player.chakra_word.activate(_word(), player.nature)
	assert_eq(player.transformation.transformation_count, count)
	player.set_nature(load("res://data/natures/water.tres") as Nature)
	player.transformation.advance(1.0)
	assert_eq(player.nature_renderer.nature.id, &"baseline", "Old callback cannot apply Fire")
	assert_eq(player.transformation._puffs.size(), 0)

func test_death_clears_pending_transformation() -> void:
	player.chakra_word.activate(_word(), player.nature)
	player.take_hit({"damage": 10000.0})
	player.transformation._process(0.1)
	assert_eq(player.nature_renderer.nature.id, &"baseline")
	assert_eq(player.transformation._puffs.size(), 0)

func test_chakra_spend_snaps_and_refill_never_exceeds_actual_chakra() -> void:
	var hud := CombatHUD.new()
	add_child_autofree(hud)
	hud.set_process(false)
	hud.on_chakra_changed(0, 100)
	assert_eq(hud._display_chakra, 0.0)
	hud.on_chakra_changed(100, 100)
	hud._process(0.25)
	assert_gt(hud._display_chakra, 0.0)
	assert_lt(hud._display_chakra, 1.0, "Refill catches up gradually")
	hud.on_chakra_changed(5, 100)
	assert_almost_eq(hud._display_chakra, 0.05, 0.0001)
	hud._process(1.0)
	assert_almost_eq(hud._display_chakra, 0.05, 0.0001)
	hud.on_nature_changed(player.nature)
	assert_eq(hud._chakra_liquid.get_shader_parameter("fill_colour"), player.nature.effect_color)

func test_source_nature_tints_moving_cone() -> void:
	var move: TaijutsuMove = player.taijutsu_style.moves[0]
	player._on_taijutsu_move_started(move)
	player._on_taijutsu_active_started(move)
	assert_eq(player.air_force_vfx._material.get_shader_parameter("tint_color"), player.nature.effect_color)
	assert_eq(player.air_force_vfx._material.get_shader_parameter("tint_amount"), 1.0)

func test_large_frame_keeps_smoke_for_the_swap_frame() -> void:
	player.chakra_word.activate(_word(), player.nature)
	player.transformation.advance(2.0)
	assert_same(player.nature_renderer.nature, player.nature)
	assert_gt(player.transformation._puffs.size(), 0, "A long frame cannot skip concealment")
	assert_eq(player.transformation._material.get_shader_parameter("transformation_age"), 0.0)
	player.transformation.advance(2.0)
	assert_eq(player.transformation._puffs.size(), 0)

func test_replacing_equipped_gear_keeps_material_bindings_safe() -> void:
	for tool: StringName in [&"sword", &"giant_shuriken", &"kunai"]:
		player.set_ninja_tool(tool)
		await get_tree().process_frame
		player.chakra_word.activate(_word(), player.nature)
		player.transformation.advance(0.1)
		player.chakra_word.advance(31.0)
		player.transformation.advance(0.1)
		assert_eq(player.nature_renderer.nature.id, &"baseline")
