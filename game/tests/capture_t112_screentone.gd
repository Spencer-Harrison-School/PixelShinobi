extends SceneTree
## T-112 visual check: the manga screentone post-process on and off, in the Shader Lab and the
## arena. Run windowed: godot --path game -s tests/capture_t112_screentone.gd -- --output=C:/path
var output: String = "user://t112_captures"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _save(label: String) -> void:
	for index: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))
	print("Captured ", label)


func _run() -> void:
	for arena: bool in [false, true]:
		var scene: Node = (load("res://rooms/arena_main.tscn" if arena else "res://render/shader_lab.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		current_scene = scene
		var renderer: PixelRenderController
		if arena:
			var room: ArenaMainController = scene.get_node("WorldViewport/ArenaWorld") as ArenaMainController
			room.encounter_director.set_physics_process(false)
			room.encounter_director.set_process(false)
			renderer = room.render_controller
		else:
			var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
			renderer = lab.render_controller
		for frame: int in 20:
			await process_frame
		# Freeze the scene so every capture shows the same moment.
		for enemy: Node in get_nodes_in_group(&"enemies"):
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
		var prefix: String = "arena" if arena else "lab"
		var profile: VisualStyleProfile = renderer.style_profile
		var was: bool = profile.screentone_enabled
		for on: bool in [true, false]:
			profile.screentone_enabled = on
			await _save("%s_screentone_%s" % [prefix, "on" if on else "off"])
			print("%s screentone active=%s" % [prefix, renderer.is_screentone_active()])
		# Tuning variants: --variant=name:prop=value,prop=value (repeatable).
		for argument: String in OS.get_cmdline_user_args():
			if not argument.begins_with("--variant="):
				continue
			var spec: PackedStringArray = argument.trim_prefix("--variant=").split(":")
			var saved: Dictionary = {}
			profile.screentone_enabled = true
			for pair: String in spec[1].split(","):
				var kv: PackedStringArray = pair.split("=")
				var prop: String = "screentone_" + kv[0]
				saved[prop] = profile.get(prop)
				profile.set(prop, str_to_var(kv[1]))
			await _save("%s_variant_%s" % [prefix, spec[0]])
			for prop: String in saved:
				profile.set(prop, saved[prop])
		profile.screentone_enabled = was
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	quit()
