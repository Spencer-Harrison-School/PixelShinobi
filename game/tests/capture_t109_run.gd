extends SceneTree
## T-109: repeatable strips through the existing lab review and both gameplay scenes.
## godot --path game -s res://tests/capture_t109_run.gd -- --output=<absolute directory>
var output: String = "user://t109_captures"
const CROP: Vector2i = Vector2i(96, 80)
const PHASES: Array[float] = [0.0, 0.16, 0.28, 0.36, 0.45, 0.66, 0.85, 1.0]


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _hide_enemies() -> void:
	# The arena director may have a pending spawn coroutine after its process is disabled.
	for enemy: Node in get_nodes_in_group(&"enemies"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		(enemy as Node3D).visible = false


func _tile(viewport: SubViewport, camera: Camera3D, model: Node3D) -> Image:
	_hide_enemies()
	for frame: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = viewport.get_texture().get_image()
	var centre: Vector2i = Vector2i(camera.unproject_position(model.global_position + Vector3.UP * 0.85))
	# The shipped profile renders at 2x then presents at logical resolution. Crop at that
	# logical grid so the whole character fits and screenshots show gameplay-scale detail.
	var ss: int = 2 if (camera as PixelCameraController).style_profile.supersample_2x_enabled else 1
	img.resize(img.get_width() / ss, img.get_height() / ss, Image.INTERPOLATE_NEAREST)
	centre = Vector2i(Vector2(centre) / float(ss))
	var tile: Image = img.get_region(Rect2i(centre - CROP / 2, CROP))
	tile.resize(CROP.x * 3, CROP.y * 3, Image.INTERPOLATE_NEAREST)
	return tile


func _strip(tiles: Array[Image], label: String) -> void:
	var w: int = tiles[0].get_width()
	var h: int = tiles[0].get_height()
	var img: Image = Image.create(w * tiles.size(), h, false, tiles[0].get_format())
	for i: int in tiles.size():
		img.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, Vector2i(w, h)), Vector2i(i * w, 0))
	img.save_png(output.path_join(label + ".png"))
	print("Captured ", label)


func _run() -> void:
	# Review-mode strips use its real scrubbing path, including first/last-frame handoffs.
	var lab_scene: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	root.add_child(lab_scene)
	current_scene = lab_scene
	for frame: int in 8:
		await process_frame
	var lab: ShaderLabController = lab_scene.get_node("WorldViewport/LabWorld") as ShaderLabController
	var viewport: SubViewport = lab_scene.get_node("WorldViewport") as SubViewport
	var camera: Camera3D = lab_scene.find_child("PixelCameraController", true, false) as Camera3D
	var model: Node3D = lab.prepare_model_capture()
	model.rotation.y = PI * 0.5
	lab.set_review_active(true)
	lab.review().set_onion(false)
	lab.review().set_mocap(false)
	(camera as PixelCameraController).style_profile.ortho_size = 18.0
	for clip: StringName in [&"run_launch", &"run", &"dash_land"]:
		lab.review().select_clip(clip)
		var tiles: Array[Image] = []
		for phase: float in PHASES:
			lab.review().set_frame(roundi(phase * lab.review().frame_count()))
			tiles.append(await _tile(viewport, camera, model))
		_strip(tiles, "review_" + String(clip))
	root.remove_child(lab_scene)
	lab_scene.queue_free()
	await process_frame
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
			lab = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
			lab._combat_preview.playing = false
			player = lab._combat_preview.player
		player.enable_player_input = true
		player.set_physics_process(false)
		player.weave_input.set_physics_process(false)
		viewport = scene.get_node("WorldViewport") as SubViewport
		camera = viewport.get_camera_3d()
		for enemy: Node in get_nodes_in_group(&"enemies"):
			enemy.set_physics_process(false)
			enemy.set_process(false)
			(enemy as Node3D).position += Vector3(8, 0, -8)
		player.control_yaw = 0.0
		var origin: Vector3 = player.global_position + Vector3(-4, 0, -3)
		await process_frame
		var prefix: String = "arena" if arena else "lab"
		# Real movement, run launch and release/skid through the controller at fixed 60 Hz.
		# Physics is called manually so render waits do not advance simulation between samples.
		for tool: StringName in [&"kunai", &"shuriken", &"sword", &"giant_shuriken"]:
			player.set_ninja_tool(tool)
			player.global_position = origin
			player.velocity = Vector3.ZERO
			player.heading = Vector3.ZERO
			player._physics_process(1.0 / 60.0)
			await process_frame
			Input.action_press(&"move_right")
			var tiles: Array[Image] = []
			for frame: int in 78:
				if frame == 48:
					Input.action_release(&"move_right")
				_hide_enemies()
				player._physics_process(1.0 / 60.0)
				await physics_frame
				if frame % 6 == 0:
					tiles.append(await _tile(viewport, camera, player))
			print(prefix, " ", tool, " travel=", player.global_position.distance_to(origin),
				" end_clip=", player.animator.current_animation_name())
			_strip(tiles, prefix + "_start_run_stop_" + String(tool))
			if tool == &"giant_shuriken":
				player.animator.update_wire_hold(true, true, 4.5, Vector2(0.5, 0.2))
				player.animator.tick(0.2)
				var layers: Array[Image] = [await _tile(viewport, camera, player)]
				player.animator.play_weave_sign(Sign.UP)
				player.animator.update_weave_locomotion(true, 4.5)
				player.animator.tick(0.2)
				layers.append(await _tile(viewport, camera, player))
				_strip(layers, prefix + "_wire_weave")
		# Shared landing and moving dash exit, driven by the same real controller path.
		for moving: bool in [false, true]:
			player.global_position = origin
			player.velocity = Vector3.ZERO
			player.facing = Vector3.RIGHT
			player.heading = Vector3.ZERO
			player._cooldown_remaining = 0.0
			if moving:
				Input.action_press(&"move_right")
			player._physics_process(1.0 / 60.0)
			assert(player.start_dash())
			var tiles: Array[Image] = []
			for frame: int in 48:
				_hide_enemies()
				player._physics_process(1.0 / 60.0)
				await physics_frame
				if frame % 4 == 0:
					tiles.append(await _tile(viewport, camera, player))
			Input.action_release(&"move_right")
			_strip(tiles, prefix + ("_dash_moving" if moving else "_dash_standing"))
		await RenderingServer.frame_post_draw
		(scene as PixelRenderController).capture_world_frame().save_png(output.path_join(prefix + "_full.png"))
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	quit()
