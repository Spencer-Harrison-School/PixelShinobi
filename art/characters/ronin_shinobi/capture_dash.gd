extends SceneTree
## T-078: in-engine capture of the dash (smoke puff, lunge, ghost trail, skid stop), for review.
##
##   godot --path game -s <repo>/art/characters/ronin_shinobi/capture_dash.gd -- --out=<dir> [--moving | --run-stop | --launch]
##
## Loads the Shader Lab in Fluid Combat mode (the game's real 640x360 pipeline, compositor
## included), dashes the player toward screen right and saves every frame of the dash and its
## landing, cropped round the player and enlarged 3x (nearest), as a grid: dash_gamezoom.png.
## Also saves one full internal-resolution frame mid-dash (dash_full.png). --moving holds the
## stick through the dash, so the run takes over instead of the skid stop.

const SCENE: String = "res://render/shader_lab.tscn"
const CROP: Vector2i = Vector2i(200, 100)
const ENLARGE: int = 3
const FRAMES: int = 36
const COLUMNS: int = 4


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir: String = ""
	var moving: bool = false
	var run_stop: bool = false
	var launch: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg == "--moving":
			moving = true
		elif arg == "--run-stop":
			run_stop = true
		elif arg == "--launch":
			launch = true
	if out_dir.is_empty():
		push_error("capture_dash: pass --out=<dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scene: Node = (load(SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	for _i: int in 10:
		await process_frame
	var world: ShaderLabController = scene.find_child("LabWorld", true, false) as ShaderLabController
	var viewport: SubViewport = scene.find_child("WorldViewport", true, false) as SubViewport
	var camera: Camera3D = scene.find_child("PixelCameraController", true, false) as Camera3D
	(scene.find_child("UILayer", true, false) as CanvasLayer).visible = false
	world.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	var preview: ShaderLabCombatPreview = world._combat_preview
	preview.target_attacks = false
	preview.set_distance(3.5)
	var player: PlayerController = preview.player
	if OS.get_environment("GT_LEN") != "":
		player.dash_vfx.profile.ghost_length = float(OS.get_environment("GT_LEN"))
	for _i: int in 30:
		await process_frame
	# Dash along the camera's screen-right, on the floor.
	var right: Vector3 = camera.global_basis.x
	right.y = 0.0
	right = right.normalized()
	if launch:
		# From a standstill, push the stick toward screen left: the run launch.
		Input.action_press(&"move_left")
		await _capture(viewport, camera, player, -right, out_dir, "launch_gamezoom.png")
		Input.action_release(&"move_left")
		quit(0)
		return
	if run_stop:
		# Run toward screen left (away from the sparring partner) at full speed, then let go.
		Input.action_press(&"move_left")
		for _i: int in 40:
			await physics_frame
		Input.action_release(&"move_left")
		await _capture(viewport, camera, player, -right, out_dir, "run_stop_gamezoom.png")
		quit(0)
		return
	if moving:
		Input.action_press(&"move_right")
	player.facing = right
	player.heading = right if moving else Vector3.ZERO
	player._cooldown_remaining = 0.0
	if not player.start_dash():
		push_error("capture_dash: dash refused")
		quit(1)
		return
	var tiles: Array[Image] = []
	for frame: int in FRAMES:
		await RenderingServer.frame_post_draw
		var img: Image = viewport.get_texture().get_image()
		if frame == 6:
			img.save_png(out_dir.path_join("dash_full.png"))
		# Crop round the player, a little behind it so the trail and the puff stay in frame.
		var focus: Vector3 = player.global_position - right * 1.2
		var centre: Vector2i = Vector2i(camera.unproject_position(focus + Vector3(0.0, 0.7, 0.0)))
		var tile: Image = img.get_region(Rect2i(centre - CROP / 2, CROP))
		tile.resize(CROP.x * ENLARGE, CROP.y * ENLARGE, Image.INTERPOLATE_NEAREST)
		tiles.append(tile)
	if moving:
		Input.action_release(&"move_right")
	_save_grid(tiles, out_dir.path_join("dash_moving_gamezoom.png" if moving else "dash_gamezoom.png"))
	print("capture_dash: wrote %d frames to %s" % [tiles.size(), out_dir])
	quit(0)


func _save_grid(tiles: Array[Image], path: String) -> void:
	var w: int = tiles[0].get_width()
	var h: int = tiles[0].get_height()
	var rows: int = ceili(float(tiles.size()) / COLUMNS)
	var grid: Image = Image.create(w * COLUMNS, h * rows, false, tiles[0].get_format())
	for i: int in tiles.size():
		grid.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, Vector2i(w, h)), Vector2i((i % COLUMNS) * w, (i / COLUMNS) * h))
	grid.save_png(path)


func _capture(viewport: SubViewport, camera: Camera3D, player: PlayerController, right: Vector3, out_dir: String, file: String) -> void:
	var tiles: Array[Image] = []
	for frame: int in FRAMES:
		await RenderingServer.frame_post_draw
		var img: Image = viewport.get_texture().get_image()
		var focus: Vector3 = player.global_position - right * 0.6
		var centre: Vector2i = Vector2i(camera.unproject_position(focus + Vector3(0.0, 0.7, 0.0)))
		var tile: Image = img.get_region(Rect2i(centre - CROP / 2, CROP))
		tile.resize(CROP.x * ENLARGE, CROP.y * ENLARGE, Image.INTERPOLATE_NEAREST)
		tiles.append(tile)
	_save_grid(tiles, out_dir.path_join(file))
	print("capture_dash: wrote %d frames to %s" % [tiles.size(), out_dir])
