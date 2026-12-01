extends SceneTree
## Graphical QA in the two supported scenes. No standalone scene is created.
## --path game -s res://tests/capture_t063_telegraphs.gd -- --output=C:/path/to/captures

var _output: String = "user://t063_captures"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			_output = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(_output)
	_run.call_deferred()


func _pose(enemy: Grunt, state: Grunt.State, progress: float) -> void:
	enemy.state = state
	enemy._recovering_attack = true
	var duration: float = enemy.definition.telegraph_time
	if state == Grunt.State.LUNGE:
		duration = enemy.definition.attack_active_time
	elif state == Grunt.State.RECOVER:
		duration = enemy.definition.attack_recovery
	enemy._remaining = duration * (1.0 - progress)
	enemy._update_visual()
	enemy._physics_process(0.0)


func _save(filename: String) -> void:
	for index: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_output.path_join(filename + ".png"))
	print("Captured ", filename)


func _run() -> void:
	for arena: bool in [false, true]:
		var scene: Node = (load("res://rooms/arena_main.tscn" if arena else "res://render/shader_lab.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		current_scene = scene
		var actors: Array[Grunt] = []
		var player: PlayerController
		if arena:
			var room: ArenaMainController = scene.get_node("WorldViewport/ArenaWorld") as ArenaMainController
			player = room.player
			room.encounter_director.start()
			room.encounter_director.set_physics_process(false)
			for child: Node in room.encounter_director.get_children():
				if child is Grunt:
					actors.append(child as Grunt)
		else:
			var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
			lab._combat_preview.playing = false
			player = lab._combat_preview.player
			actors.append(lab._combat_preview.target)
		player.enable_player_input = false
		player.set_physics_process(false)
		player.weave_input.set_physics_process(false)
		for index: int in actors.size():
			var enemy: Grunt = actors[index]
			enemy.set_physics_process(false)
			enemy.definition = enemy.definition.duplicate() as EnemyDef
			enemy.telegraph.definition = enemy.definition
			enemy.telegraph_profile = enemy.telegraph_profile.duplicate() as EnemyTelegraphProfile
			enemy.telegraph_profile.color_enabled = false
			enemy.telegraph.profile = enemy.telegraph_profile
			if arena:
				enemy.definition.attack_threat = mini(index, 3) as EnemyDef.Threat
				enemy.global_position = player.global_position + Vector3(-3.0 + float(index) * 1.5, 0.0, -2.0)
			enemy._direction = (player.global_position - enemy.global_position).normalized()
		for phase: int in 4:
			for enemy: Grunt in actors:
				_pose(enemy, [Grunt.State.WINDUP, Grunt.State.LUNGE, Grunt.State.RECOVER, Grunt.State.RECOVER][phase], [0.7, 0.8, 0.25, 0.85][phase])
			await _save(("arena" if arena else "lab") + ["_windup", "_contact", "_recovery_early", "_recovery_late"][phase])
		if not arena:
			for intent: int in EnemyDef.AttackIntent.size():
				actors[0].definition.attack_intent = intent as EnemyDef.AttackIntent
				_pose(actors[0], Grunt.State.WINDUP, 0.7)
				await _save("lab_intent_%d" % intent)
			await _capture_pedestal(player, actors[0])
		else:
			var runner: Grunt = actors[0]
			runner.global_position = player.global_position + Vector3(-5, 0.1, 0)
			runner.state = Grunt.State.APPROACH
			runner.set_ai_enabled(true)
			runner.velocity = Vector3.ZERO
			runner.run_motion.was_moving = false
			for index: int in 25:
				await physics_frame
				runner._physics_process(1.0 / 60.0)
			await _save("arena_enemy_running")
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	quit()


func _capture_pedestal(player: PlayerController, enemy: Grunt) -> void:
	enemy.collision_layer = 0
	player.global_position = Vector3(-3, -0.13, 0)
	player.velocity = Vector3.ZERO
	player.enable_player_input = true
	Input.action_press(&"move_right")
	for index: int in 65:
		await physics_frame
		player.step_simulation(1.0 / 60.0, false)
		if index == 24:
			await _save("lab_player_on_pedestal")
	Input.action_release(&"move_right")
	player.enable_player_input = false
	await _save("lab_player_off_pedestal")
	player.global_position = Vector3(0, 0, -2)
	var pursuit_target := Node3D.new()
	enemy.get_parent().add_child(pursuit_target)
	pursuit_target.global_position = Vector3(7, 0, 0)
	enemy.target = pursuit_target
	enemy.collision_layer = 4
	enemy.global_position = Vector3(-3, -0.13, 0)
	enemy.velocity = Vector3.ZERO
	enemy.state = Grunt.State.APPROACH
	enemy.set_ai_enabled(true)
	enemy.definition.attack_intent = EnemyDef.AttackIntent.LUNGE
	enemy.run_motion.was_moving = false
	for index: int in 110:
		await physics_frame
		enemy._physics_process(1.0 / 60.0)
		if index == 40:
			await _save("lab_enemy_on_pedestal")
	await _save("lab_enemy_off_pedestal")
