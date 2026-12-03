extends SceneTree
## Offline capture helper that loads the two supported scenes. No independent test scene.


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var output: String = ProjectSettings.globalize_path("res://../art/previews/T-121")
	DirAccess.make_dir_recursive_absolute(output)
	for entry: String in ["lab", "arena"]:
		var path: String = "res://render/shader_lab.tscn" if entry == "lab" else "res://rooms/arena_main.tscn"
		var renderer: PixelRenderController = (load(path) as PackedScene).instantiate() as PixelRenderController
		root.add_child(renderer)
		await process_frame
		var world: Node3D = renderer.world_viewport.get_child(0) as Node3D
		var player: PlayerController
		if entry == "lab":
			var lab := world as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
			player = lab._combat_preview.player
		else:
			player = (world as ArenaMainController).player
		player.enable_player_input = false
		player.set_nature(load("res://data/natures/lightning.tres") as Nature)
		# Allow initial material propagation, enemy spawning and render pipelines to settle.
		for i: int in range(45):
			await process_frame
		for enemy: Node in get_nodes_in_group("enemies"):
			enemy.set_physics_process(false)
			enemy.set_process(false)
		player.set_physics_process(false)
		for soft_cel: bool in [true, false]:
			renderer.style_profile.apply_render_preset(soft_cel)
			for i: int in range(12):
				await RenderingServer.frame_post_draw
			var name: String = entry + ("_soft_cel" if soft_cel else "_pixel")
			renderer.capture_world_frame().save_png(output.path_join(name + ".png"))
		renderer.style_profile.apply_render_preset(true)
		player.set_physics_process(true)
		player.trigger_light_attack()
		for i: int in range(8):
			await RenderingServer.frame_post_draw
		renderer.capture_world_frame().save_png(output.path_join(entry + "_attack.png"))
		player.cast_jutsu_slot(0)
		for i: int in range(10):
			await RenderingServer.frame_post_draw
		renderer.capture_world_frame().save_png(output.path_join(entry + "_jutsu.png"))
		renderer.queue_free()
		await process_frame
		await process_frame
	print("T-121 captures saved to ", output)
	quit()
