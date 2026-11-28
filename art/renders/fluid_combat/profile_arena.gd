extends SceneTree
## Reproducible same-arena workload. Run against baseline and current worktrees.
## --script ABSOLUTE_PROFILE_SCRIPT -- --report=ABSOLUTE_JSON [--low-res]
var arena: Node
var player: PlayerController
var frames: int = 0
var cpu: Array[float] = []
var gpu: Array[float] = []
var process_times: Array[float] = []
var physics_times: Array[float] = []
var frame_times: Array[float] = []
var viewports: Array[Viewport] = []
var report: String = ""
var low_res: bool = false
var capture: String = ""

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			report = argument.trim_prefix("--report=")
		if argument.begins_with("--capture="):
			capture = argument.trim_prefix("--capture=")
		if argument == "--low-res":
			low_res = true
	call_deferred("begin")

func begin() -> void:
	arena = load("res://rooms/arena_main.tscn").instantiate()
	root.add_child(arena)
	player = arena.get_node("WorldViewport/ArenaWorld/Player") as PlayerController
	player.enable_player_input = false
	# Same automated input pattern and immortal combatants keep the workload stable.
	viewports.append(root)
	for node: Node in arena.find_children("*", "SubViewport", true, false):
		viewports.append(node as Viewport)
	for viewport: Viewport in viewports:
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
	if low_res:
		(arena as PixelRenderController).set_internal_resolution(Vector2i(320, 180))

func _process(delta: float) -> bool:
	if player == null:
		return false
	frames += 1
	player.health = player.max_health
	for enemy: Node in get_nodes_in_group(&"enemies"):
		if enemy is Grunt:
			(enemy as Grunt).health = 10000.0
	if frames % 20 == 0:
		var nearest: Node3D
		var distance: float = INF
		for enemy: Node in get_nodes_in_group(&"enemies"):
			if enemy is Node3D and player.global_position.distance_squared_to((enemy as Node3D).global_position) < distance:
				nearest = enemy as Node3D
				distance = player.global_position.distance_squared_to(nearest.global_position)
		if nearest != null:
			var offset: Vector3 = nearest.global_position - player.global_position
			offset.y = 0.0
			player.aim = offset.normalized()
		if frames % 60 == 0:
			player.trigger_heavy_press()
		else:
			player.trigger_light_attack()
	if frames % 20 == 4:
		player.trigger_heavy_release()
	if frames > 1440:
		var render_cpu: float = RenderingServer.get_frame_setup_time_cpu()
		var render_gpu: float = 0.0
		for viewport: Viewport in viewports:
			render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport.get_viewport_rid())
			render_gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid())
		cpu.append(render_cpu)
		gpu.append(render_gpu)
		process_times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		physics_times.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		frame_times.append(delta * 1000.0)
	if frames >= 2040:
		var data: Dictionary = {"godot": Engine.get_version_info().string, "gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(), "resolution": "320x180" if low_res else "640x360", "warmup_frames": 1440, "sample_frames": cpu.size(), "render_cpu_ms": summarize(cpu), "render_gpu_ms": summarize(gpu), "process_ms": summarize(process_times), "physics_ms": summarize(physics_times), "frame_interval_ms": summarize(frame_times), "notes": "Same arena with automated L/L/H presses every 20 rendered frames. Combatants kept alive. Process/physics metrics are Godot monitors, render timings sum all viewports plus CPU frame setup. GPU and CPU measures may overlap; do not add them. Frame interval reflects display pacing. Cloth from separate T-029 worktree is not included."}
		if not report.is_empty():
			var file: FileAccess = FileAccess.open(report, FileAccess.WRITE)
			file.store_string(JSON.stringify(data, "  ") + "\n")
		print("PROFILE: ", JSON.stringify(data))
		if not capture.is_empty():
			root.get_texture().get_image().save_png(capture)
		quit()
	return false

func summarize(values: Array[float]) -> Dictionary:
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return {"median": sorted[sorted.size() / 2], "p95": sorted[int(sorted.size() * 0.95)]}
