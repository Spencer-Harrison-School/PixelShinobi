extends SceneTree
## T-126: capture the player wearing each nature (enhancement word active) with that nature's hit
## playing beside it, in the arena with the default rendering profile.
## Run: godot --path game -s tests/capture_t126_nature_player.gd


func _initialize() -> void:
	call_deferred("_capture")


func _frames(count: int) -> void:
	for i: int in range(count):
		await RenderingServer.frame_post_draw


func _capture() -> void:
	var output: String = ProjectSettings.globalize_path("res://../art/previews/T-126")
	DirAccess.make_dir_recursive_absolute(output)
	var renderer := (load("res://rooms/arena_main.tscn") as PackedScene).instantiate() as PixelRenderController
	root.add_child(renderer)
	await process_frame
	var world: Node3D = renderer.world_viewport.get_child(0) as Node3D
	var player: PlayerController = world.player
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
	for id: String in ["fire", "water", "lightning", "gale", "stone"]:
		var nature := load("res://data/natures/%s.tres" % id) as Nature
		player.set_nature(nature)
		for word: ChakraWordDef in player.available_chakra_words():
			if word.is_enhancement():
				player.chakra_word.activate(word, nature)
		# Long enough for the smoke cover to swap the palette and clear.
		await _frames(70)
		player._feedback.reset()
		player._feedback.contact(player.global_position + Vector3(0.9, 1.25, -0.5), Vector3(0.8, 0.2, -0.4), true, nature.effect_color, null,
			{ImpactFeedback.ELEMENTAL: player.strikes_carry_nature(), ImpactFeedback.NATURE: player.nature})
		(player._feedback._bursts.back().material_override as ShaderMaterial).set_shader_parameter("progress", 0.3)
		await _frames(9)
		renderer.capture_world_frame().save_png(output.path_join("player_%s.png" % id))
		player._feedback.reset()
	print("T-126 nature player captures saved to ", output)
	quit()