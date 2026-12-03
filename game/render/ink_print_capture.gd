extends SceneTree
## Loads the existing scenes for deterministic GPU captures and input/camera verification.


func _initialize() -> void:
	call_deferred("_capture")


func _frames(count: int) -> void:
	for i: int in range(count):
		await RenderingServer.frame_post_draw


func _capture() -> void:
	var output: String = ProjectSettings.globalize_path("res://../art/previews/T-122")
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
		camera.orbit_input_enabled = false
		await _frames(45)
		for enemy: Node in get_nodes_in_group("enemies"):
			enemy.set_physics_process(false)
			enemy.set_process(false)
		player.enable_player_input = false
		player.global_position = Vector3(0.0, 0.1, 3.0)
		player.velocity = Vector3.ZERO
		player.heading = Vector3.ZERO
		player.facing = Vector3.FORWARD
		player.set_nature(load("res://data/natures/lightning.tres") as Nature)
		await _frames(12)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_ink_print.png"))
		camera.rotate_orbit(Vector2(-0.7, 0.08))
		await _frames(12)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_orbit.png"))
		camera.rotate_orbit(Vector2(0.7, -0.08))
		player.trigger_light_attack()
		await _frames(8)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_attack.png"))
		await _frames(30)
		var cast: bool = player.cast_jutsu_slot(0)
		print(entry, " lightning cast succeeded: ", cast)
		await _frames(12)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_jutsu.png"))
		# Render comparison retains the selected perspective and framing.
		renderer.style_profile.apply_render_preset(true)
		await _frames(12)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_soft_cel.png"))
		# Exercise the actual SubViewport input route while the GPU window supports mouse capture.
		camera.orbit_input_enabled = true
		player.enable_player_input = true
		camera.capture_mouse()
		var before_yaw: float = camera.orbit_yaw
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(10.0, 0.0)
		motion.screen_relative = Vector2(10.0, 0.0)
		renderer.style_profile.apply_render_preset(false)
		renderer.push_world_input(motion)
		assert(is_equal_approx(camera.orbit_yaw, before_yaw - 10.0 * camera.mouse_sensitivity), "Mouse look must use display pixels through the SubViewport")
		camera.release_mouse()
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		renderer.push_world_input(click)
		assert(camera.blocks_primary_click(), "Recapture click must be suppressed")
		if world is ShaderLabController:
			(world as ShaderLabController).set_ui_visible(true)
		else:
			(world as ArenaMainController).visual_settings_panel.set_panel_open(true)
		await physics_frame
		await process_frame
		assert(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Menus must release the cursor")
		print(entry, " display-space orbit, recapture and menu cursor checks passed")
		renderer.queue_free()
		await process_frame
		await process_frame
	print("T-122 captures saved to ", output)
	quit()
