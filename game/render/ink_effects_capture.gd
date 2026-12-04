extends SceneTree
## Capture the aligned effects through the existing Shader Lab and arena.


func _initialize() -> void:
	call_deferred("_capture")


func _frames(count: int) -> void:
	for i: int in range(count):
		await RenderingServer.frame_post_draw


func _capture() -> void:
	var output: String = ProjectSettings.globalize_path("res://../art/previews/T-123")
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
		await _frames(30)
		for enemy: Node in get_nodes_in_group("enemies"):
			enemy.set_physics_process(false)
			enemy.set_process(false)
		player.enable_player_input = false
		player.global_position = Vector3(0, 0.1, 2.0)
		player.heading = Vector3.ZERO
		player.facing = Vector3.FORWARD
		player.velocity = Vector3.ZERO
		player.trigger_light_attack()
		for i: int in range(90):
			await physics_frame
			if player.air_force_vfx.is_playing():
				break
		player.set_physics_process(false)
		if world is ShaderLabController:
			(world as ShaderLabController)._combat_preview.set_physics_process(false)
		player.air_force_vfx.set_time(player.taijutsu_style.moves[0].air_force_travel * 0.5)
		await _frames(3)
		camera.rotate_orbit(Vector2(-0.5, 0.0))
		await _frames(3)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_taijutsu.png"))
		camera.rotate_orbit(Vector2(0.5, 0.0))
		player.air_force_vfx.stop()
		player._feedback.profile.camera_impulse_enabled = false
		var contact: Vector3 = player.global_position + Vector3(-1.2, 1.4, -0.8)
		player._feedback.set_process(false)
		player._feedback.contact(contact, Vector3.FORWARD, false, Color.RED)
		player._feedback._bursts.back().material_override.set_shader_parameter("progress", 0.22)
		await _frames(3)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_ink_hit.png"))
		player._feedback.reset()
		await _frames(20)
		for family: StringName in [&"hand", &"kick"]:
			player._feedback.contact(contact, Vector3.FORWARD, false, Color.RED, null, {ImpactFeedback.FAMILY: family})
			player._feedback._bursts.back().material_override.set_shader_parameter("progress", 0.22)
			await _frames(3)
			renderer.capture_world_frame().save_png(output.path_join(entry + "_" + String(family) + "_hit.png"))
			player._feedback.reset()
			await _frames(3)
		var fire := CombustionVfx.new()
		var water := ChakraFlowVfx.new()
		var lightning := OverchargeVfx.new()
		world.add_child(fire)
		world.add_child(water)
		world.add_child(lightning)
		fire.spawn_explosion(contact - Vector3.UP * 0.75, 1.2, false, Color("f04432"))
		water.spawn_payoff_splash(contact + Vector3.LEFT * 1.8 - Vector3.UP * 0.85, Color("299ceb"))
		lightning.spawn_lightning_strike(contact + Vector3.RIGHT * 1.8 - Vector3.UP * 1.9, Color("9262ff"))
		fire.set_process(false)
		water.set_process(false)
		lightning.set_process(false)
		fire._bursts[0]["material"].set_shader_parameter("progress", 0.25)
		water._splashes[0]["material"].set_shader_parameter("progress", 0.25)
		lightning._strikes[0]["material"].set_shader_parameter("progress", 0.25)
		await _frames(3)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_elemental_hits.png"))
		fire.queue_free()
		water.queue_free()
		lightning.queue_free()
		await _frames(35)
		player.set_ninja_tool(&"sword")
		player._feedback.set_process(true)
		player.set_physics_process(true)
		if world is ShaderLabController:
			(world as ShaderLabController)._combat_preview.set_physics_process(true)
		player.trigger_tool_link()
		for i: int in range(90):
			await physics_frame
			if player.taijutsu.phase == TaijutsuRouter.Phase.ACTIVE and not player._blade_trails.is_empty() and player._blade_trails[0].mesh.get_surface_count() > 0:
				break
		player.set_physics_process(false)
		if world is ShaderLabController:
			(world as ShaderLabController)._combat_preview.set_physics_process(false)
		await _frames(3)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_blade_trail.png"))
		var cover: ShaderMaterial = player.dash_vfx.smoke_material().duplicate() as ShaderMaterial
		cover.set_shader_parameter("transformation_cover", true)
		cover.set_shader_parameter("transformation_age", 0.3)
		var cloud := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.65
		sphere.height = 1.3
		cloud.mesh = sphere
		cloud.material_override = cover
		world.add_child(cloud)
		cloud.global_position = contact + Vector3.LEFT * 0.5
		await _frames(3)
		renderer.capture_world_frame().save_png(output.path_join(entry + "_smoke.png"))
		renderer.queue_free()
		await process_frame
		await process_frame
	print("T-123 captures saved to ", output)
	quit()
