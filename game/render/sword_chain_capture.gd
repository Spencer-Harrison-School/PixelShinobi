extends SceneTree
## Motion review through the two supported scenes. The same helper can run against the
## preceding worktree for identical-camera before/after footage.

var output: String = "C:/Users/Spenc/Projects/PixelMages-T124-frames/after"
var stills_only: bool = false
var transitions_only: bool = false
var proof: String = "res://../art/previews/T-124/after"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--stills-only":
			stills_only = true
		if argument == "--transitions-only":
			transitions_only = true
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
		if argument.begins_with("--proof="):
			proof = argument.trim_prefix("--proof=")
	call_deferred("_run")


func _draw() -> void:
	await RenderingServer.frame_post_draw


func _run() -> void:
	proof = ProjectSettings.globalize_path(proof) if proof.begins_with("res://") else proof
	DirAccess.make_dir_recursive_absolute(output)
	DirAccess.make_dir_recursive_absolute(proof)
	var metrics: Array[Dictionary] = []
	for entry: String in ["lab", "arena"]:
		var scene := (load("res://render/shader_lab.tscn" if entry == "lab" else "res://rooms/arena_main.tscn") as PackedScene).instantiate() as PixelRenderController
		root.add_child(scene)
		await process_frame
		var world: Node3D = scene.world_viewport.get_child(0) as Node3D
		var player: PlayerController
		if world is ShaderLabController:
			var lab := world as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
			lab._combat_preview.set_physics_process(false)
			player = lab._combat_preview.player
		else:
			player = (world as ArenaMainController).player
		player.enable_player_input = false
		player.set_physics_process(false)
		player.weave_input.set_physics_process(false)
		player.aim_assist_enabled = false
		player.set_ninja_tool(&"sword")
		var camera := scene.world_viewport.get_camera_3d() as ThirdPersonCamera
		camera.orbit_input_enabled = false
		camera.orbit_yaw = -0.35
		for i: int in range(12):
			await physics_frame
			await _draw()
		var enemies: Array[Node] = get_nodes_in_group("enemies")
		for enemy: Node in enemies:
			if not is_instance_valid(enemy):
				continue
			enemy.set_physics_process(false)
			(enemy as Grunt).set_ai_enabled(false)
		for hit: bool in [false, true]:
			if stills_only or transitions_only:
				break
			var label: String = entry + ("_hit" if hit else "_whiff")
			var directory: String = output.path_join(label)
			DirAccess.make_dir_recursive_absolute(directory)
			player.taijutsu.cancel_all()
			player._set_state(PlayerController.State.MOVE)
			player.clear_impact_slowdown()
			player._feedback.reset()
			player.global_position = Vector3(0.0, 0.1, 2.0)
			player.velocity = Vector3.ZERO
			player.facing = Vector3.FORWARD
			player.visual.rotation.y = PI
			player._tool_combo_position = 0
			for index: int in range(enemies.size()):
				var enemy := enemies[index] as Grunt
				if not is_instance_valid(enemy):
					continue
				enemy.health = 10000.0
				enemy.global_position = Vector3(0.0, 0.1, 0.0) if hit and index == 0 else Vector3(8.0, 0.1, -7.0)
			await physics_frame
			player.trigger_tool_link()
			var queued: Dictionary = {}
			for frame: int in range(132):
				await physics_frame
				var move: TaijutsuMove = player.taijutsu.current_move
				if move != null and move != player.tool_definition.link_combo[2] and player.taijutsu.phase == TaijutsuRouter.Phase.ACTIVE and not queued.has(move.id):
					player.trigger_tool_link()
					queued[move.id] = true
				player.step_simulation(1.0 / 60.0, false)
				for node: Node in enemies:
					if not is_instance_valid(node):
						continue
					(node as Grunt)._physics_process(1.0 / 60.0)
				await _draw()
				scene.capture_world_frame().save_png(directory.path_join("%04d.png" % frame))
		if transitions_only:
			for style_id: String in ["wind_step", "gentle_palm"]:
				player.set_taijutsu_style(load("res://data/taijutsu/" + style_id + ".tres") as TaijutsuStyle)
				await _transition_reel(player, enemies, scene, output.path_join(entry + "_" + style_id + "_transitions"))
		if entry == "lab" and not transitions_only:
			for enemy: Node in enemies:
				if not is_instance_valid(enemy):
					continue
				(enemy as Node3D).global_position = Vector3(30.0, 0.0, -30.0)
			player.taijutsu.cancel_all()
			player._set_state(PlayerController.State.MOVE)
			player.global_position = Vector3(0.0, 0.1, 2.0)
			player._feedback.reset()
			camera.arm_length = 3.6
			for index: int in range(3):
				var move: TaijutsuMove = player.tool_definition.link_combo[index]
				player.animator.play_move(move)
				player.animator.sync_move(move, move.startup, 0.0)
				for view: Dictionary in [{"name": "rear", "yaw": -0.35}, {"name": "side", "yaw": PI * 0.5}, {"name": "front", "yaw": PI}]:
					camera.orbit_yaw = view["yaw"]
					for i: int in range(20):
						await physics_frame
						await _draw()
					scene.capture_world_frame().save_png(proof.path_join("cut_%d_%s.png" % [index + 1, view["name"]]))
				var clip: Animation = player.animator._anim_player.get_animation(move.animation)
				metrics.append({"clip": String(move.animation), "source_contact_frame": clip.length * move.animation_contact * 60.0,
					"source_recovery_frame": clip.length * move.animation_recovery * 60.0,
					"game_contact_seconds": move.startup, "game_handoff_seconds": move.startup + move.active + move.transition_time})
		scene.queue_free()
		await process_frame
		await process_frame
	var file: FileAccess = FileAccess.open(proof.path_join("motion_markers.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics, "	"))
	print("Sword chain capture completed in ", output)
	quit()


func _transition_reel(player: PlayerController, enemies: Array[Node], scene: PixelRenderController, directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	player.taijutsu.cancel_all()
	player._set_state(PlayerController.State.MOVE)
	player.clear_impact_slowdown()
	player._feedback.reset()
	player.global_position = Vector3(0.0, 0.1, 2.0)
	player.facing = Vector3.FORWARD
	player.visual.rotation.y = PI
	player.velocity = Vector3.FORWARD * player.move_speed
	player.animator.play_locomotion(true)
	player._tool_combo_position = 0
	player.tool_ammo.advance(100.0)
	for enemy: Node in enemies:
		(enemy as Node3D).global_position = Vector3(8.0, 0.1, -7.0)
	player.trigger_tool_link()
	var stage: int = 0
	var idle_seconds: float = 0.0
	for frame: int in range(180):
		await physics_frame
		var move: TaijutsuMove = player.taijutsu.current_move
		if stage == 0 and move == null:
			idle_seconds += 1.0 / 60.0
			if idle_seconds >= 0.18:
				player.trigger_tool_link()
				stage = 1
		elif stage == 1 and move == player.tool_definition.link_combo[1] and player.taijutsu.phase == TaijutsuRouter.Phase.ACTIVE:
			player.trigger_light_attack()
			stage = 2
		elif stage == 2 and move != null and player.taijutsu_style.moves.has(move) and player.taijutsu.phase == TaijutsuRouter.Phase.ACTIVE:
			player.trigger_tool_link()
			stage = 3
		elif stage == 3 and move == player.tool_definition.link_combo[2] and player.taijutsu.phase == TaijutsuRouter.Phase.ACTIVE:
			player.trigger_tool_throw()
			stage = 4
		elif stage == 4 and move == player.tool_definition.b_move and player.taijutsu.phase == TaijutsuRouter.Phase.ACTIVE and player.taijutsu.phase_elapsed > 0.15:
			player.start_dash()
			stage = 5
		player.step_simulation(1.0 / 60.0, false)
		await _draw()
		scene.capture_world_frame().save_png(directory.path_join("%04d.png" % frame))
	assert(stage == 5, "Late sword, taijutsu, spin and dash boundaries must all execute")
	print("Transition reel passed: ", directory)
