extends SceneTree
## Integration check using the two existing scenes, never a standalone test scene.
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	for scene_path: String in ["res://render/shader_lab.tscn", "res://rooms/arena_main.tscn"]:
		var scene: Node = (load(scene_path) as PackedScene).instantiate()
		root.add_child(scene)
		await process_frame
		await physics_frame
		var player: PlayerController
		var target: Grunt
		if scene is ShaderLabController:
			var lab := scene as ShaderLabController
			lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
			lab._combat_preview.playing = false
			player = lab._combat_preview.player
			target = lab._combat_preview.target
		else:
			player = get_first_node_in_group("player") as PlayerController
			target = get_first_node_in_group("enemies") as Grunt
		_check(player != null and target != null, scene_path + ": live combat actors")
		if player != null and target != null:
			# The human disabled vocals in the shipped profile; opt in only for diagnostics.
			for voice: CombatVoice in [player.combat_voice, target.combat_voice]:
				voice.profile = voice.profile.duplicate() as CombatVoiceProfile
				voice.profile.enabled = true
			player.enable_player_input = false
			player.set_physics_process(false)
			target.set_physics_process(false)
			player.taijutsu.cancel_all()
			player.state = PlayerController.State.MOVE
			player.velocity = Vector3(6, 0, 0)
			var at: Vector3 = player.position
			_check(player.trigger_light_attack(), scene_path + ": attack starts")
			_check(player.combat_voice._voices.size() == 1, scene_path + ": attack vocal")
			for index: int in range(6):
				player.step_simulation(1.0 / 60.0, false)
			_check(player.position.x > at.x + 0.2, scene_path + ": moving attack slides")
			player.take_hit(Hit.make(1.0))
			_check(player.combat_voice._voices.size() == 1 and player.combat_voice._last_hurt >= 0, scene_path + ": player hurt vocal")
			target.take_hit(Hit.make(1.0))
			_check(target.combat_voice._last_hurt >= 0, scene_path + ": enemy hurt vocal")
			print("T115 scene checked: ", scene_path)
		scene.queue_free()
		await process_frame
		await process_frame
	print("T115 scene failures: ", failures)
	quit(1 if failures > 0 else 0)
