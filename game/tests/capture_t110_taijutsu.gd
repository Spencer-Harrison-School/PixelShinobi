extends SceneTree
## T-110 visual checks in the two supported scenes: taijutsu air force from the limb to the real
## reach, the impact on a locked enemy at long range, a miss, and (Shader Lab) the reach overlay.
## Run windowed: godot --path game -s tests/capture_t110_taijutsu.gd -- --output=C:/path/to/captures
var output: String = "user://t110_captures"

## [style path, move index, hit?, lock angle (degrees, + = right), distance as a fraction of R]
const CASES: Array = [
	["res://data/taijutsu/wind_step.tres", 0, true, 112.5, 0.85],
	["res://data/taijutsu/wind_step.tres", 2, true, -20.0, 0.92],
	["res://data/taijutsu/gentle_palm.tres", 0, true, -112.5, 0.9],
	["res://data/taijutsu/gentle_palm.tres", 2, false, 0.0, 0.0],
]


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _save(label: String) -> void:
	for index: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))
	print("Captured ", label)


func _step(player: PlayerController, seconds: float) -> void:
	var frames: int = maxi(1, int(ceil(seconds * 60.0)))
	for i: int in frames:
		player.step_simulation(1.0 / 60.0, false)
		await process_frame


func _run() -> void:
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
			var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
			lab._combat_preview.playing = false
			lab._combat_preview.set_show_reach(true)
			player = lab._combat_preview.player
		player.enable_player_input = false
		player.set_physics_process(false)
		player.weave_input.set_physics_process(false)
		player.aim_assist_strength = 1.0
		await process_frame
		var origin: Vector3 = player.global_position
		var base: Vector3 = Vector3.FORWARD if arena else Vector3.RIGHT
		var enemies: Array[Node] = get_nodes_in_group(&"enemies")
		for enemy: Node in enemies:
			enemy.set_physics_process(false)
			if enemy.has_method("set_ai_enabled"):
				enemy.call("set_ai_enabled", false)
		var prefix: String = "arena" if arena else "lab"
		for case: Array in CASES:
			var style: TaijutsuStyle = load(case[0]) as TaijutsuStyle
			player.set_taijutsu_style(style)
			player.taijutsu.cancel_all()
			player._set_state(PlayerController.State.MOVE)
			player.taijutsu.chain_position = int(case[1])
			player.taijutsu.stance = style.moves[int(case[1])].entry_stances[0]
			player.global_position = origin
			player.facing = base
			player.visual.rotation.y = atan2(base.x, base.z)
			for enemy: Node in enemies:
				(enemy as Node3D).global_position = origin + Vector3(12, 0, -12)
			var move: TaijutsuMove = style.moves[int(case[1])]
			if bool(case[2]) and not enemies.is_empty():
				var enemy: Node3D = enemies[0] as Node3D
				enemy.global_position = origin + base.rotated(Vector3.UP, -deg_to_rad(float(case[3]))) * move.pressure_reach * float(case[4])
				if enemy is Grunt:
					(enemy as Grunt).health = (enemy as Grunt).definition.max_health
			await physics_frame
			await physics_frame
			player._feedback.reset()
			if not player.trigger_light_attack():
				push_error("Strike did not start for %s" % move.id)
				continue
			var label: String = "%s_%s_%s" % [prefix, move.id, "hit" if bool(case[2]) else "miss"]
			var rate: float = player.effective_attack_playback_rate()
			await _step(player, (move.startup + move.air_force_travel * 0.5) / rate)
			await _save(label + "_1_front")
			await _step(player, (move.air_force_travel * 0.5 + 0.02) / rate)
			await _save(label + "_2_landed")
			print("%s lock=%s reach=%.2f vfx=%s" % [label, player._lock_target, player._strike_reach, player.air_force_vfx.is_playing()])
			await _step(player, 0.6)
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	quit()
