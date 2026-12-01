extends SceneTree
## Capture the existing lab modes and arena HUD for T-107 review.
var output: String = "user://t107_captures"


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


func _run() -> void:
	var lab_scene: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	root.add_child(lab_scene)
	current_scene = lab_scene
	var lab: ShaderLabController = lab_scene.get_node("WorldViewport/LabWorld") as ShaderLabController
	lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
	lab._combat_preview.playing = false
	await _save("game_view")
	lab.set_model_mode(ShaderLabController.ModelMode.CHAKRA_JUTSU)
	await _save("jutsu_view")
	root.remove_child(lab_scene)
	lab_scene.queue_free()
	await process_frame
	var arena: Node = (load("res://rooms/arena_main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	await _save("arena")
	quit()
