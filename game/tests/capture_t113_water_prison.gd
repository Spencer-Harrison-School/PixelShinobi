extends SceneTree
## T-113 visual check: Water Prison's banded water spheres in the Shader Lab and the arena,
## just formed and mid-trap. Run windowed:
## godot --path game -s tests/capture_t113_water_prison.gd -- --output=C:/path/to/captures
var output: String = "user://t113_captures"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))
	print("Captured ", label)


func _wait(seconds: float) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _run() -> void:
	for arena: bool in [false, true]:
		var scene: Node = (load("res://rooms/arena_main.tscn" if arena else "res://render/shader_lab.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		current_scene = scene
		var player: PlayerController
		var forward: Vector3
		if arena:
			var room: ArenaMainController = scene.get_node("WorldViewport/ArenaWorld") as ArenaMainController
			room.encounter_director.set_physics_process(false)
			room.encounter_director.set_process(false)
			player = room.player
			forward = Vector3.FORWARD
		else:
			var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
			player = lab._combat_preview.player
			forward = Vector3.RIGHT
		player.enable_player_input = false
		await _wait(0.5)
		player.set_nature(load("res://data/natures/water.tres") as Nature)
		player.aim = forward
		player.facing = forward
		player.chakra_bar.flow(10000.0, -1)
		var center: Vector3 = player.global_position + forward * 3.2
		var side: Vector3 = forward.cross(Vector3.UP)
		var offsets: Array[Vector3] = [side * -0.9, side * 0.9, forward * 0.6]
		var index: int = 0
		for enemy: Node in get_nodes_in_group(&"enemies"):
			if enemy.has_method("set_ai_enabled"):
				enemy.call("set_ai_enabled", false)
			(enemy as Node3D).global_position = center + (offsets[index] if index < offsets.size() else Vector3(12, 0, -12))
			index += 1
		await _wait(0.2)
		var prefix: String = "arena" if arena else "lab"
		var spawned: Array[WaterPrisonShape] = []
		player.jutsu_spawner.jutsu_spawned.connect(func(s: Node3D, _c: JutsuCast) -> void:
			if s is WaterPrisonShape:
				spawned.append(s as WaterPrisonShape))
		if not player.cast_jutsu_slot(0) or spawned.is_empty():
			push_error("Water Prison did not cast in %s" % prefix)
			continue
		var prison: WaterPrisonShape = spawned[0]
		# Drive the prison clock by hand so each frame lands on a known moment of the sequence.
		prison.set_physics_process(false)
		if not arena:
			scene.get_node("WorldViewport/LabWorld")._combat_preview.playing = false
		var marks: Array = [["1_rise", prison.rise_time * 0.55], ["2_swelled", prison.rise_time], ["3_snap", prison.rise_time + prison.snap_time * 0.6], ["4_pop", prison.capture_delay() + prison.pop_time * 0.55], ["5_settled", prison.capture_delay() + 0.6]]
		for mark: Array in marks:
			while prison.age < float(mark[1]) - 0.0001:
				prison._physics_process(minf(1.0 / 120.0, float(mark[1]) - prison.age))
			await process_frame
			await process_frame
			await _save("%s_water_prison_%s" % [prefix, mark[0]])
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	quit()
