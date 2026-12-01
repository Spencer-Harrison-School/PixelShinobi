extends SceneTree
## Visual checks in the two supported scenes. -- --output=C:/path/to/captures
var output: String = "user://t108_captures"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _save(label: String) -> void:
	for index: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))
	print("Captured ", label)


func _run() -> void:
	for arena: bool in [false, true]:
		var scene: Node = (load("res://rooms/arena_main.tscn" if arena else "res://render/shader_lab.tscn") as PackedScene).instantiate()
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
			lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
			lab._combat_preview.playing = false
			player = lab._combat_preview.player
		player.enable_player_input = false
		player.set_physics_process(false)
		player.weave_input.set_physics_process(false)
		player.aim_assist_enabled = false
		await process_frame
		var origin: Vector3 = player.global_position
		var enemies: Array[Node] = get_nodes_in_group(&"enemies")
		for enemy: Node in enemies:
			enemy.set_physics_process(false)
			(enemy as Node3D).global_position = origin + Vector3(8, 0, -8)
			if enemy.has_method("set_ai_enabled"):
				enemy.call("set_ai_enabled", false)
		await physics_frame
		var prefix: String = "arena" if arena else "lab"
		for tool: StringName in [&"kunai", &"shuriken", &"giant_shuriken", &"sword"]:
			player.taijutsu.cancel_all()
			player._set_state(PlayerController.State.MOVE)
			player.global_position = origin
			player.set_ninja_tool(tool)
			# Picker notifications reset the stage; move targets after selection settles.
			for enemy: Node in enemies:
				(enemy as Node3D).global_position = origin + Vector3(8, 0, -8)
			await physics_frame
			player.facing = Vector3.FORWARD if arena else Vector3.RIGHT
			player._feedback.reset()
			if tool == &"kunai":
				player.trigger_tool_throw()
				player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
				var projectile: NinjaToolProjectile = player._tool_projectiles.back()
				projectile.step(0.12)
				await _save(prefix + "_kunai_wire")
				if not enemies.is_empty():
					var enemy: Node3D = enemies[0] as Node3D
					enemy.global_position = origin + player.facing * 4.0
					projectile.global_position = enemy.global_position + Vector3.UP
					projectile.stick_in(enemy)
					player.taijutsu.advance(1.0)
					player.trigger_tool_link()
					player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
					await _save(prefix + "_kunai_yank")
					enemy.global_position = origin + Vector3(8, 0, -8)
					await physics_frame
			elif tool == &"shuriken":
				player.trigger_tool_link()
				player.taijutsu.advance(player.tool_definition.link_move.startup + 0.001)
				for projectile: NinjaToolProjectile in player._tool_projectiles:
					projectile.step(0.08)
				await _save(prefix + "_shuriken_fan")
			elif tool == &"giant_shuriken":
				player.trigger_tool_link()
				player.taijutsu.held_tool_move = player.tool_definition.link_move
				player.taijutsu.held_duration_limit = player.tool_definition.link_hold_max_duration
				player.taijutsu.hold_tool_active = true
				player.taijutsu.advance(0.7)
				player.animator.sync_tool_hold(player.tool_definition, player.taijutsu.held_elapsed)
				await _save(prefix + "_giant_hold")
				player.taijutsu.advance(2.5)
				assert(not player.taijutsu.is_attacking(), "The held attack must time out without another Y press")
				player.animator.play_locomotion(false)
				player.animator.tick(0.1)
				await _save(prefix + "_giant_timeout")
			else:
				for combo: int in 3:
					player.trigger_tool_link()
					var move: TaijutsuMove = player.taijutsu.current_move
					for sample: int in 14:
						player.taijutsu.advance((move.startup + move.active * 0.6) / 14.0)
						player.animator.sync_move(move, player.taijutsu.move_elapsed, 0.016)
						await process_frame
						player._update_blade_trails(0.016)
					await _save(prefix + "_sword_%d" % (combo + 1))
					for trail: BladeSlashTrail in player._blade_trails:
						print("Sword trail samples: ", trail._tips.size(), " surfaces: ", trail.mesh.get_surface_count())
					player.taijutsu.advance(1.0)
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	quit()
