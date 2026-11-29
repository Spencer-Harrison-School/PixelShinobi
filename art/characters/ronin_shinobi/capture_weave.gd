extends SceneTree
## T-071: in-engine capture of the Ronin's hand-sign weaving animations (prayer clap + 4 seals).
##
##   godot --path game -s <repo>/art/characters/ronin_shinobi/capture_weave.gd -- --out=<dir>
##
## Captures:
## 1. `weave_poses_closeup.png` and `weave_poses_gamezoom.png`: side-by-side held poses for
##    [weave (prayer), weave_up, weave_right, weave_down, weave_left, twin_weave].
## 2. `weave_entry_strip.png`: key beats of the RT prayer-clap entry (`weave`).
## 3. `weave_up_strip.png`, `weave_right_strip.png`, `weave_down_strip.png`, `weave_left_strip.png`:
##    key beats of each directional sign (start -> pull apart -> snap -> hold).

const SCENE: String = "res://render/shinobi_render_test.tscn"
const CROP: Vector2i = Vector2i(64, 64)
const ENLARGE: int = 4
const CLOSE_CROP: Vector2i = Vector2i(280, 320)

const POSE_CLIPS: Array[StringName] = [
	&"weave", &"weave_up", &"weave_right", &"weave_down", &"weave_left", &"twin_weave",
]
const SIGN_CLIPS: Array[StringName] = [
	&"weave_up", &"weave_right", &"weave_down", &"weave_left",
]
const ENTRY_BEATS: Array[float] = [0.00, 0.08, 0.13, 0.20, 0.50]
const SIGN_BEATS: Array[float] = [0.00, 0.22, 0.34, 0.42, 0.72]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	if out_dir.is_empty():
		push_error("capture_weave: pass --out=<dir>")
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
	if player == null:
		push_error("capture_weave: no AnimationPlayer found")
		quit(1)
		return

	# Slight 3/4 front angle toward the camera so chest clearance and silhouette both read clearly.
	model.rotation = Vector3(0.0, 0.24, 0.0)
	player.speed_scale = 0.0

	var profile: VisualStyleProfile = (camera as PixelCameraController).style_profile
	var start_size: float = profile.ortho_size

	# 1. Held-pose lineup across all 6 weave clips (close-up + 640x360 game zoom).
	var close_poses: Array[Image] = []
	var game_poses: Array[Image] = []
	for zoom: int in 2:
		profile.ortho_size = 3.2 if zoom == 0 else 18.0
		for clip: StringName in POSE_CLIPS:
			if not player.has_animation(clip):
				push_error("capture_weave: missing clip %s" % clip)
				quit(1)
				return
			player.play(clip)
			var length: float = player.get_animation(clip).length
			var sample_t: float = 0.50 if clip == &"weave" or clip == &"twin_weave" else 0.72
			player.seek(sample_t * length, true)
			for _i: int in 4:
				await RenderingServer.frame_post_draw
			var img: Image = viewport.get_texture().get_image()
			var focus_y: float = 1.15 if zoom == 0 else 0.85
			var centre: Vector2i = Vector2i(camera.unproject_position(model.global_position + Vector3(0.0, focus_y, 0.0)))
			if zoom == 0:
				close_poses.append(_safe_crop(img, centre, CLOSE_CROP))
			else:
				var tile: Image = _safe_crop(img, centre, CROP)
				tile.resize(CROP.x * ENLARGE, CROP.y * ENLARGE, Image.INTERPOLATE_NEAREST)
				game_poses.append(tile)

	_save_strip(close_poses, out_dir.path_join("weave_poses_closeup.png"))
	_save_strip(game_poses, out_dir.path_join("weave_poses_gamezoom.png"))

	# 2. Entry clap beat strip (close-up).
	profile.ortho_size = 3.2
	var entry_tiles: Array[Image] = []
	player.play(&"weave")
	var entry_len: float = player.get_animation(&"weave").length
	for beat: float in ENTRY_BEATS:
		player.seek(beat * entry_len, true)
		for _i: int in 4:
			await RenderingServer.frame_post_draw
		var img: Image = viewport.get_texture().get_image()
		var centre: Vector2i = Vector2i(camera.unproject_position(model.global_position + Vector3(0.0, 1.15, 0.0)))
		entry_tiles.append(_safe_crop(img, centre, CLOSE_CROP))
	_save_strip(entry_tiles, out_dir.path_join("weave_entry_strip.png"))

	# 3. Directional sign pull-apart -> snap -> hold strips (close-up).
	for clip: StringName in SIGN_CLIPS:
		var tiles: Array[Image] = []
		player.play(clip)
		var clip_len: float = player.get_animation(clip).length
		for beat: float in SIGN_BEATS:
			player.seek(beat * clip_len, true)
			for _i: int in 4:
				await RenderingServer.frame_post_draw
			var img: Image = viewport.get_texture().get_image()
			var centre: Vector2i = Vector2i(camera.unproject_position(model.global_position + Vector3(0.0, 1.15, 0.0)))
			tiles.append(_safe_crop(img, centre, CLOSE_CROP))
		_save_strip(tiles, out_dir.path_join("%s_strip.png" % clip))

	profile.ortho_size = start_size
	print("capture_weave: wrote review strips to %s" % out_dir)
	quit(0)


func _safe_crop(img: Image, centre: Vector2i, size: Vector2i) -> Image:
	var x: int = clampi(centre.x - size.x / 2, 0, maxi(0, img.get_width() - size.x))
	var y: int = clampi(centre.y - size.y / 2, 0, maxi(0, img.get_height() - size.y))
	return img.get_region(Rect2i(x, y, mini(size.x, img.get_width()), mini(size.y, img.get_height())))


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
