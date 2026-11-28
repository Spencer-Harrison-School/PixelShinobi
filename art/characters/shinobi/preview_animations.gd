extends SceneTree
## Runs the existing Shinobi preview scene with animation selection and QA captures.
## godot --path game --script ../art/characters/shinobi/preview_animations.gd
## Optional: -- --animation=light_3 --output=C:/out/light_3.png --time=0.22
## Headless validation: same command with --headless and -- --validate

const CLIPS: Array[String] = [
	"idle", "run", "dash", "light_1", "light_2", "light_3", "launcher", "guard_break",
	"charged_heavy", "dash_strike", "weave", "twin_weave", "cast_release", "hit", "death"
]
const LOOPS: Array[String] = ["idle", "run", "weave", "twin_weave"]
var player: AnimationPlayer


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var preview: Node3D = load("res://actors/player/model/shinobi_preview.tscn").instantiate()
	root.add_child(preview)
	await process_frame
	player = preview.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		push_error("GLB has no AnimationPlayer")
		quit(1)
		return
	if "--validate" in OS.get_cmdline_user_args():
		_validate(preview)
		return
	var selected: String = _arg("--animation=", "idle")
	if not player.has_animation(selected):
		push_error("Unknown animation: " + selected)
		quit(1)
		return
	var layer: CanvasLayer = CanvasLayer.new()
	preview.add_child(layer)
	var chooser: OptionButton = OptionButton.new()
	chooser.position = Vector2(24, 24)
	chooser.add_theme_font_size_override("font_size", 24)
	for clip: String in CLIPS:
		chooser.add_item(clip)
	chooser.select(CLIPS.find(selected))
	chooser.item_selected.connect(func(index: int) -> void: player.play(CLIPS[index]))
	layer.add_child(chooser)
	player.play(selected)
	if selected == "death":
		var camera: Camera3D = root.get_camera_3d()
		camera.position += Vector3(0.0, -0.5, 0.6)
		camera.size = 2.8
	var capture: String = _arg("--output=", "")
	if capture != "":
		player.pause()
		player.seek(_arg("--time=", "0.22").to_float(), true)
		for frame: int in 8:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capture)
		quit()


func _validate(preview: Node3D) -> void:
	var failures: int = 0
	var skeleton: Skeleton3D = preview.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.get_bone_count() != 29:
		push_error("Expected 29-bone humanoid and cloth skeleton")
		failures += 1
	var materials: Array[String] = []
	for mesh: Node in preview.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = mesh as MeshInstance3D
		if instance.skin == null:
			continue
		for surface: int in instance.mesh.get_surface_count():
			materials.append(instance.get_active_material(surface).resource_name)
	materials.sort()
	var expected: Array[String] = ["Cloak", "Eyes", "Hood", "Ink", "Leather", "Scarf", "ScarfShadeA", "ScarfShadeB", "ScarfShadeC", "Trim", "Trousers", "Wraps"]
	if materials != expected:
		push_error("Material names changed: " + str(materials))
		failures += 1
	for clip: String in player.get_animation_list():
		if clip == "RESET":
			continue
		if not player.has_animation(clip):
			push_error("Missing clip: " + clip)
			failures += 1
			continue
		var animation: Animation = player.get_animation(clip)
		var looped: bool = animation.loop_mode == Animation.LOOP_LINEAR
		if animation.length <= 0.0 or animation.get_track_count() == 0 or looped != (clip in LOOPS):
			push_error("Invalid clip length, tracks, or loop flag: " + clip)
			failures += 1
		player.play(clip)
		var first_pose: Array[Transform3D] = []
		for sample: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			player.seek(animation.length * sample, true)
			if skeleton != null:
				for bone: int in skeleton.get_bone_count():
					var pose: Transform3D = skeleton.get_bone_global_pose(bone)
					if sample == 0.0:
						first_pose.append(pose)
					if not pose.is_finite():
						push_error("Nonfinite pose: " + clip)
						failures += 1
					if looped and sample == 1.0 and not pose.is_equal_approx(first_pose[bone]):
						push_error("Loop seam: " + clip + "/" + skeleton.get_bone_name(bone))
						failures += 1
		print("Validated ", clip, ": ", animation.length, "s, loop=", looped)
	print("T-018 validation failures: ", failures)
	quit(0 if failures == 0 else 1)


func _arg(prefix: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return fallback
