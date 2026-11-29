extends SceneTree
## T-059: in-engine capture of the Ronin's run, for review against the key-frame sheet.
##
##   godot --path game -s <repo>/art/characters/ronin_shinobi/capture_run.gd -- --out=<dir> [--clip=run]
##
## Loads the render test scene (the game's 640x360 pixel pipeline, edges and lighting), turns the
## model side-on, and saves the clip's eight sheet beats twice: at game zoom (the real pixels,
## cropped round the character and enlarged 4x with nearest filtering, so you see what the
## player sees), and in close-up. Writes <clip>_gamezoom.png and <clip>_closeup.png.

const SCENE: String = "res://render/shinobi_render_test.tscn"
const BEATS: Array[float] = [0.10, 0.21, 0.33, 0.45, 0.60, 0.71, 0.83, 0.95]  # mid-stance, toe-off, flight, reach, x2
const CROP: Vector2i = Vector2i(64, 64)
const ENLARGE: int = 4
const CLOSE_CROP: Vector2i = Vector2i(300, 330)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir: String = ""
	var clip: StringName = &"run"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--clip="):
			clip = StringName(arg.trim_prefix("--clip="))
	if out_dir.is_empty():
		push_error("capture_run: pass --out=<dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scene: Node = (load(SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	for _i: int in 10:
		await process_frame
	var world: ShinobiRenderTestController = scene.find_child("TestWorld", true, false) as ShinobiRenderTestController
	var viewport: SubViewport = scene.find_child("WorldViewport", true, false) as SubViewport
	var camera: Camera3D = scene.find_child("PixelCameraController", true, false) as Camera3D
	(scene.find_child("UILayer", true, false) as CanvasLayer).visible = false
	world.turntable_enabled = false
	var orb: Node3D = scene.find_child("EffectOrb", true, false) as Node3D
	if orb != null:
		orb.visible = false
	var model: Node3D = world._shinobi_model
	var player: AnimationPlayer = _find_player(model)
	if player == null or not player.has_animation(clip):
		push_error("capture_run: no clip %s" % clip)
		quit(1)
		return
	# Side-on, running toward screen right (the camera looks down -Z from +Z).
	model.rotation = Vector3(0.0, PI * 0.5, 0.0)
	player.play(clip)
	player.speed_scale = 0.0
	var length: float = player.get_animation(clip).length
	var game_tiles: Array[Image] = []
	var close_tiles: Array[Image] = []
	var profile: VisualStyleProfile = (camera as PixelCameraController).style_profile
	var start_size: float = profile.ortho_size
	for zoom: int in 2:
		profile.ortho_size = 18.0 if zoom == 0 else 3.6   # the game's own zoom, then close-up
		for beat: float in BEATS:
			player.seek(beat * length, true)
			for _i: int in 4:
				await RenderingServer.frame_post_draw
			var img: Image = viewport.get_texture().get_image()
			var centre: Vector2i = Vector2i(camera.unproject_position(model.global_position + Vector3(0.0, 0.75, 0.0)))
			if zoom == 0:
				var tile: Image = img.get_region(Rect2i(centre - CROP / 2, CROP))
				tile.resize(CROP.x * ENLARGE, CROP.y * ENLARGE, Image.INTERPOLATE_NEAREST)
				game_tiles.append(tile)
			else:
				close_tiles.append(img.get_region(Rect2i(centre - CLOSE_CROP / 2, CLOSE_CROP)))
	profile.ortho_size = start_size
	_save_strip(game_tiles, out_dir.path_join("%s_gamezoom.png" % clip))
	_save_strip(close_tiles, out_dir.path_join("%s_closeup.png" % clip))
	print("capture_run: wrote %s beats of %s to %s" % [BEATS.size(), clip, out_dir])
	quit(0)


func _save_strip(tiles: Array[Image], path: String) -> void:
	var w: int = tiles[0].get_width()
	var h: int = tiles[0].get_height()
	var strip: Image = Image.create(w * tiles.size(), h, false, tiles[0].get_format())
	for i: int in tiles.size():
		strip.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, Vector2i(w, h)), Vector2i(i * w, 0))
	strip.save_png(path)


func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_player(child)
		if found != null:
			return found
	return null
