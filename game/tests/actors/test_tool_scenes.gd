extends GutTest
## Exercise the existing run pickers and live gameplay adapters in both supported scenes.


func _freeze(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children():
		_freeze(child)


func _exercise_tool(player: PlayerController, picker: RunPicker, index: int) -> void:
	picker.player = player
	picker.select_tool(index)
	assert_not_null(player.tool_definition)
	assert_eq(player.tool_definition.id, RunPicker.TOOL_IDS[index])
	player.enable_player_input = false
	player.set_physics_process(false)
	player.taijutsu.cancel_all()
	player._set_state(PlayerController.State.MOVE)
	var capacity: int = player.tool_ammo.capacity
	assert_true(player.trigger_tool_throw())
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	assert_eq(player.tool_ammo.available(), capacity - 1)
	if player.tool_definition.b_action == NinjaToolDef.BAction.THROW:
		assert_eq(player._tool_projectiles.size(), 1)
		assert_false(player._tool_projectiles[0].is_physics_processing(), "adapter owns projectile clock")
	else:
		assert_true(player.is_invulnerable(), "twin spin activates from the real picker")
		assert_eq(player._tool_projectiles.size(), 0)
	player.step_simulation(player.tool_definition.recharge_time + 0.01, false)
	assert_eq(player.tool_ammo.available(), capacity)


func test_arena_run_picker_activates_all_tools_with_ammo_hud() -> void:
	var arena: Node = (load("res://rooms/arena_main.tscn") as PackedScene).instantiate()
	add_child_autofree(arena)
	_freeze(arena)
	var world: ArenaMainController = arena.get_node("WorldViewport/ArenaWorld") as ArenaMainController
	assert_not_null(world)
	for index: int in RunPicker.TOOL_IDS.size():
		_exercise_tool(world.player, world.visual_settings_panel._run_picker, index)
		assert_true(world.combat_hud._ammo_label.text.contains("%d / %d" % [world.player.tool_ammo.capacity, world.player.tool_ammo.capacity]))


func test_shader_lab_picker_and_pause_use_the_player_tool_clock() -> void:
	var scene: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
	lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	var preview: ShaderLabCombatPreview = lab._combat_preview
	preview.set_live_controls(false)
	_freeze(scene)
	var picker := RunPicker.new()
	scene.add_child(picker)
	for index: int in RunPicker.TOOL_IDS.size():
		_exercise_tool(preview.player, picker, index)
	picker.select_tool(RunPicker.TOOL_IDS.find(&"kunai"))  # a throwing tool for the pause check
	preview.player.taijutsu.cancel_all()
	preview.player._set_state(PlayerController.State.MOVE)
	assert_true(preview.player.trigger_tool_throw())
	preview.player.taijutsu.advance(preview.player.tool_definition.b_move.startup + 0.001)
	var projectile: NinjaToolProjectile = preview.player._tool_projectiles.back()
	var at: Vector3 = projectile.global_position
	var remaining: float = preview.player.tool_ammo.remaining(projectile.token)
	preview.playing = false
	preview._physics_process(0.5)
	assert_eq(projectile.global_position, at, "lab pause freezes projectile flight")
	assert_eq(preview.player.tool_ammo.remaining(projectile.token), remaining, "lab pause freezes its inventory clock")
