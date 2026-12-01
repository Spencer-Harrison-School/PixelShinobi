extends SceneTree
## T-110: measures each light-chain move's effective reach by binary search: the farthest
## stationary sparring partner (center distance straight ahead) that the real player move hits.
## Run: godot --headless --path game -s tests/measure_t110_reach.gd


func _initialize() -> void:
	_run.call_deferred()


func _hits_at(style: TaijutsuStyle, move: TaijutsuMove, distance: float, lateral: float = 0.0) -> bool:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var player: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.enable_player_input = false
	world.add_child(player)
	player.set_physics_process(false)
	player.weave_input.set_physics_process(false)
	player.aim_assist_enabled = false
	player.collision_mask &= ~MeleeHitbox.ENEMIES_LAYER_MASK
	var target: SparringPartner = (load("res://actors/enemies/sparring_partner.tscn") as PackedScene).instantiate() as SparringPartner
	target.definition = (load("res://data/enemies/sparring_partner.tres") as EnemyDef).duplicate() as EnemyDef
	target.definition.max_health = 10000.0
	world.add_child(target)
	target.set_physics_process(false)
	target.set_ai_enabled(false)
	target.global_position = Vector3(lateral, 0.0, -distance)
	var library: TaijutsuStyle = style.duplicate() as TaijutsuStyle
	var copy: TaijutsuMove = move.duplicate() as TaijutsuMove
	copy.entry_stances = [&"neutral"]
	library.moves = [copy]
	player.set_taijutsu_style(library)
	player.facing = Vector3.FORWARD
	var hit: Array[bool] = [false]
	player.confirmed_contact.connect(func(_event: Dictionary) -> void: hit[0] = true)
	await physics_frame
	player.trigger_light_attack()
	for i: int in 90:
		player.step_simulation(1.0 / 60.0, false)
		target.global_position = Vector3(lateral, 0.0, -distance)
		if hit[0] or player.state != PlayerController.State.ATTACK:
			break
		await physics_frame
	world.queue_free()
	await process_frame
	return hit[0]


func _run() -> void:
	for path: String in ["res://data/taijutsu/wind_step.tres", "res://data/taijutsu/gentle_palm.tres"]:
		var style: TaijutsuStyle = load(path) as TaijutsuStyle
		for move: TaijutsuMove in style.moves:
			if OS.get_cmdline_user_args().has("--scan"):
				var row: String = ""
				for d: float in [0.5, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.4]:
					row += " %.1f:%s" % [d, "Y" if await _hits_at(style, move, d) else "-"]
				print("SCAN ", move.id, row)
				continue
			var low: float = 0.8
			var high: float = 6.0
			if not await _hits_at(style, move, low):
				print("%s %s: no hit even at %.2f" % [style.id, move.id, low])
				continue
			for i: int in 12:
				var mid: float = (low + high) * 0.5
				if await _hits_at(style, move, mid):
					low = mid
				else:
					high = mid
			print("REACH %s %s %.3f (pressure_reach=%.2f)" % [style.id, move.id, low, move.get("pressure_reach") if move.get("pressure_reach") != null else 0.0])
	quit()
