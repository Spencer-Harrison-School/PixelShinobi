extends SceneTree
## T-126: capture the per-nature hit effect as the player's real feedback path spawns it, in the
## Shader Lab game view and in the arena.
## Run: godot --path game -s tests/capture_t126_nature_hits.gd


func _initialize() -> void:
	call_deferred("_capture")


func _frames(count: int) -> void:
	for i: int in range(count):
		await RenderingServer.frame_post_draw


func _capture() -> void:
	var output: String = ProjectSettings.globalize_path("res://../art/previews/T-126")
	DirAccess.make_dir_recursive_absolute(output)
	for entry: String in ["lab", "arena"]:
		var path: String = "res://render/shader_lab.tscn" if entry == "lab" else "res://rooms/arena_main.tscn"
		var renderer := (load(path) as PackedScene).instantiate() as PixelRenderController
		root.add_child(renderer)
		await process_frame
		var world: Node3D = renderer.world_viewport.get_child(0) as Node3D
		if world is ShaderLabController:
			(world as ShaderLabController).set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
		var player: PlayerController = world._combat_preview.player if world is ShaderLabController else world.player
		var camera := renderer.world_viewport.get_camera_3d() as ThirdPersonCamera
		if camera != null:
			camera.orbit_input_enabled = false
		await _frames(30)
		for enemy: Node in get_nodes_in_group("enemies"):
			enemy.set_physics_process(false)
			enemy.set_process(false)
		player.enable_player_input = false
		player._feedback.profile.camera_impulse_enabled = false
		player._feedback.set_process(false)
		var centre: Vector3 = player.global_position + Vector3(0.0, 1.3, -1.6)
		var offsets: Array[float] = [-2.8, -1.4, 0.0, 1.4, 2.8]
		var ids: Array[String] = ["fire", "water", "lightning", "gale", "stone"]
		for heavy: bool in [false, true]:
			for i: int in range(ids.size()):
				var nature := load("res://data/natures/%s.tres" % ids[i]) as Nature
				player._feedback.contact(centre + Vector3.RIGHT * offsets[i], Vector3(0.6, 0.2, -1.0), heavy, nature.effect_color, null,
					{ImpactFeedback.ELEMENTAL: true, ImpactFeedback.NATURE: nature})
				(player._feedback._bursts.back().material_override as ShaderMaterial).set_shader_parameter("progress", 0.3)
			await _frames(9)
			renderer.capture_world_frame().save_png(output.path_join("%s_nature_hits_%s.png" % [entry, "heavy" if heavy else "light"]))
			player._feedback.reset()
			await _frames(4)
		renderer.queue_free()
		await process_frame
		await process_frame
	print("T-126 nature hit captures saved to ", output)
	quit()
