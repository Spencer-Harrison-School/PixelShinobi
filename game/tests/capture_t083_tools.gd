extends SceneTree
## Offline visual check using the two supported scenes. Run with Godot's graphical driver:
## --path game -s res://tests/capture_t083_tools.gd -- --output=C:/path/to/captures

var _output: String = "user://t083_captures"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			_output = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(_output)
	_run.call_deferred()


func _run() -> void:
	for arena: bool in [false, true]:
		var path: String = "res://rooms/arena_main.tscn" if arena else "res://render/shader_lab.tscn"
		var scene: Node = (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		current_scene = scene
		var player: PlayerController
		if arena:
			var room: ArenaMainController = scene.get_node("WorldViewport/ArenaWorld") as ArenaMainController
			player = room.player
			room.encounter_director.set_physics_process(false)
			room.encounter_director.set_process(false)
		else:
			var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
			lab._combat_preview.playing = false
			player = lab._combat_preview.player
		player.enable_player_input = false
		player.set_physics_process(false)
		player.weave_input.set_physics_process(false)
		player.aim_assist_enabled = false
		for enemy: Node in get_nodes_in_group(&"enemies"):
			enemy.set_physics_process(false)
			if enemy.has_method("set_ai_enabled"):
				enemy.call("set_ai_enabled", false)
		await process_frame
		var origin: Vector3 = player.global_position
		for tool: StringName in [&"giant_shuriken", &"sword"]:
			player.global_position = origin
			player.set_ninja_tool(tool)
			player.facing = Vector3.FORWARD if arena else Vector3.RIGHT
			player.trigger_tool_throw()
			player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
			if tool == &"giant_shuriken":
				var projectile: GiantShurikenProjectile = player._tool_projectiles.back() as GiantShurikenProjectile
				projectile.step(0.3)
				projectile.set_wire_input(true, Vector3.RIGHT if arena else Vector3.BACK)
				projectile.step(0.1)
			else:
				player.taijutsu.advance(0.25)
				player.animator.sync_move(player.taijutsu.current_move, player.taijutsu.move_elapsed, 0.0)
			for index: int in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var filename: String = "%s_%s.png" % ["arena" if arena else "lab", tool]
			root.get_texture().get_image().save_png(_output.path_join(filename))
			print("Captured ", filename)
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	quit()
