extends SceneTree
## T-111 reproducible captures using the two existing scenes, never an extra lab scene.
var output: String = ""
var stage: String = "lab"
var scene: Node
var player: PlayerController
var hud: CombatHUD
var world_view: SubViewport

func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
		if arg == "--arena": stage = "arena"
	_run.call_deferred()

func _save(label: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(stage + "_" + label + ".png"))

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	scene = (load("res://rooms/arena_main.tscn" if stage == "arena" else "res://render/shader_lab.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i: int in 10: await process_frame
	if stage == "lab":
		var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
		lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
		lab._combat_preview.playing = false
		player = lab._combat_preview.player
		hud = lab._game_hud
		lab._ui_visible = false
		lab._left_panel.visible = false
		lab._right_panel.visible = false
	else:
		player = (scene.find_child("ArenaWorld", true, false) as ArenaMainController).player
		hud = (scene.find_child("ArenaWorld", true, false) as ArenaMainController).combat_hud
	world_view = scene.get_node("WorldViewport") as SubViewport
	RenderingServer.viewport_set_measure_render_time(world_view.get_viewport_rid(), true)
	player.enable_player_input = false
	player.set_physics_process(false)
	player.transformation.set_process(false)
	player.air_force_vfx.set_process(false)
	for id: String in ["fire", "water", "lightning"]:
		player.set_nature(load("res://data/natures/%s.tres" % id) as Nature)
		await _save(id + "_normal")
		var word: ChakraWordDef
		for item: ChakraWordDef in player.available_chakra_words():
			if item.is_enhancement(): word = item
		player.chakra_word.activate(word, player.nature)
		player.transformation.advance(0.08)
		await _save(id + "_covered")
		player.transformation.advance(0.6)
		await _save(id + "_enhanced")
		for style_id: String in ["wind_step", "gentle_palm"]:
			player.set_taijutsu_style(load("res://data/taijutsu/%s.tres" % style_id) as TaijutsuStyle)
			var move: TaijutsuMove = player.taijutsu_style.moves[0]
			player.air_force_vfx.trigger(move, player.global_position + Vector3.UP, player.global_position, Vector3.RIGHT, 3.0, player.nature.effect_color, 1.0)
			player.air_force_vfx.set_time(move.air_force_travel * 0.6)
			if hud != null:
				hud.on_chakra_changed(35, 100)
			await _save(id + "_" + style_id + "_gust")
			player.air_force_vfx.stop()
		player.chakra_word.advance(31.0)
		player.transformation.advance(0.08)
		await _save(id + "_expiry_cover")
		player.transformation.advance(0.6)
		await _save(id + "_expired")
	for tool: StringName in [&"kunai", &"shuriken", &"sword", &"giant_shuriken"]:
		player.set_ninja_tool(tool)
		var move: TaijutsuMove = player.tool_definition.link_move
		player.animator.play_move(move)
		player.animator.sync_move(move, move.startup + move.active * 0.5, 0.0)
		player.animator._anim_player.pause()
		for word: ChakraWordDef in player.available_chakra_words():
			if word.is_enhancement(): player.chakra_word.activate(word, player.nature)
		player.transformation.advance(0.1)
		player.transformation.advance(0.7)
		await _save(String(tool) + "_extended")
		player.chakra_word.advance(31.0)
		player.transformation.advance(0.1)
		await _save(String(tool) + "_extended_expiry")
		player.transformation.advance(0.7)
	var kick: TaijutsuMove = (load("res://data/taijutsu/wind_step.tres") as TaijutsuStyle).moves[0]
	player.animator.play_move(kick)
	player.animator.sync_move(kick, kick.startup + kick.active * 0.5, 0.0)
	player.animator._anim_player.pause()
	for word: ChakraWordDef in player.available_chakra_words():
		if word.is_enhancement(): player.chakra_word.activate(word, player.nature)
	player.transformation.advance(0.1)
	player.transformation.advance(0.7)
	await _save("extended_kick")
	player.chakra_word.advance(31.0)
	player.transformation.advance(0.1)
	await _save("extended_kick_expiry")
	var gpu_ms: float = 0.0
	for i: int in 12:
		await RenderingServer.frame_post_draw
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(world_view.get_viewport_rid())
	print("T111 viewport GPU mean (smoke): ", gpu_ms / 12.0, " ms")
	print("T111 captured ", stage, " to ", output)
	quit()
