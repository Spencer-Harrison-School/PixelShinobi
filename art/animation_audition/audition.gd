extends SceneTree
## T-125 capture helper. Loads the existing Lab or arena.
const CLIPS: Array[StringName] = [&"mocap_light_1", &"light_1", &"idle", &"run"]
const CONTACT: float = 0.34
const FPS: float = 14.0
var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var spark: Sprite3D
var label: Label
var clip_index: int = 0
var elapsed: float = 0.0
var playback_paused: bool = false
var effects: bool = true
var ready_for_playback: bool = false
var capture: bool = false
var arena: bool = false
var output: String
var foot: int = -1
var captured_contact: float = CONTACT
var camera: Camera3D

func _initialize() -> void:
	call_deferred("_setup")

func _setup() -> void:
	arena = "--arena" in OS.get_cmdline_user_args()
	capture = "--capture" in OS.get_cmdline_user_args()
	output = ProjectSettings.globalize_path("res://../art/animation_audition/evidence")
	DirAccess.make_dir_recursive_absolute(output)
	var path: String = "res://rooms/arena_main.tscn" if arena else "res://render/shader_lab.tscn"
	var stage: Node = load(path).instantiate()
	root.add_child(stage)
	current_scene = stage
	for i: int in range(40):
		await process_frame
	if arena:
		model = stage.get_node("WorldViewport/ArenaWorld/Player")
		# Arena pass tests presentation with the player held in place.
		stage.get_node("WorldViewport/ArenaWorld").process_mode = Node.PROCESS_MODE_DISABLED
	else:
		model = stage.get_node("WorldViewport/LabWorld").prepare_model_capture()
	anim = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i: int in range(skeleton.get_bone_count()):
		var bone: String = skeleton.get_bone_name(i).to_lower()
		if "foot" in bone and ("right" in bone or bone.ends_with("_r") or bone.begins_with("r_")):
			foot = i
	assert(foot >= 0, "Right foot bone missing")
	for clip: StringName in CLIPS:
		assert(anim.has_animation(clip), "Missing clip " + clip)
	# Measure maximum horizontal reach for the captured kick, independently of gameplay timing.
	anim.play(CLIPS[0])
	var longest_reach: float = -1.0
	var length: float = anim.get_animation(CLIPS[0]).length
	var hips: int = skeleton.find_bone("Hips")
	assert(hips >= 0)
	for frame: int in range(121):
		var phase: float = float(frame) / 120.0
		anim.seek(phase * length, true)
		skeleton.force_update_all_bone_transforms()
		var offset: Vector3 = skeleton.get_bone_global_pose(foot).origin - skeleton.get_bone_global_pose(hips).origin
		var reach: float = Vector2(offset.x, offset.z).length()
		if reach > longest_reach:
			longest_reach = reach
			captured_contact = phase
	print("AUDITION clips=", CLIPS, " foot=", skeleton.get_bone_name(foot), " captured peak reach phase=", captured_contact)
	spark = Sprite3D.new()
	spark.texture = load("res://render/animation_audition/hit_spark_mono.png")
	spark.hframes = 8
	spark.pixel_size = 0.018
	spark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spark.no_depth_test = false
	skeleton.add_child(spark)
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	label = Label.new()
	label.position = Vector2(470, 710)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(label)
	var bridge: Node = load("res://../art/animation_audition/input_bridge.gd").new()
	bridge.handle_input = _handle_input
	root.add_child(bridge)
	camera = stage.get_node("WorldViewport").get_camera_3d()
	camera.set_process(false)
	camera.set_physics_process(false)
	anim.speed_scale = 0.0
	ready_for_playback = true
	_select_clip()
	if "--verify-controls" in OS.get_cmdline_user_args():
		await _verify_controls()
	elif capture:
		await _capture_pairs()

func _contact_phase() -> float:
	return captured_contact if clip_index == 0 else CONTACT

func _select_clip() -> void:
	anim.play(CLIPS[clip_index])
	elapsed = 0.0

func _process(delta: float) -> bool:
	if not ready_for_playback:
		return false
	if not playback_paused:
		elapsed += delta
	_sample()
	return false

func _sample() -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	var target: Vector3 = model.global_position + Vector3(0.0, 0.7, 0.0)
	camera.global_position = target + Vector3(0.0, 9.0, 9.0)
	camera.look_at(target)
	var duration: float = anim.get_animation(CLIPS[clip_index]).length
	var cycle: float = duration + 0.6 if clip_index < 2 else duration
	var time: float = fmod(elapsed, cycle)
	anim.seek(minf(time, duration), true)
	skeleton.force_update_all_bone_transforms()
	var age: float = time - _contact_phase() * duration
	spark.visible = effects and clip_index < 2 and age >= 0.0 and age < 8.0 / FPS
	spark.frame = clampi(int(maxf(age, 0.0) * FPS), 0, 7)
	spark.position = skeleton.get_bone_global_pose(foot).origin
	label.text = "%s | %s | spark %s | %s\n1 captured kick  2 authored kick  3 idle  4 run  E spark  Space pause  C proposed contact" % ["Arena presentation" if arena else "Shader Lab", CLIPS[clip_index], "ON" if effects else "OFF", "playback_paused" if playback_paused else "1x"]

func _handle_input(event: InputEvent) -> void:
	if not ready_for_playback or capture or not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			clip_index = event.keycode - KEY_1
			_select_clip()
		KEY_E:
			effects = not effects
		KEY_SPACE:
			playback_paused = not playback_paused
		KEY_C:
			playback_paused = true
			elapsed = _contact_phase() * anim.get_animation(CLIPS[clip_index]).length + 0.01
		KEY_ESCAPE:
			quit()

func _capture_pairs() -> void:
	playback_paused = true
	for index: int in range(2):
		clip_index = index
		_select_clip()
		for enabled: bool in [false, true]:
			effects = enabled
			elapsed = _contact_phase() * anim.get_animation(CLIPS[index]).length + 0.01
			_sample()
			for i: int in range(5):
				await process_frame
			await RenderingServer.frame_post_draw
			var name: String = "%s_%s_%s.png" % ["arena" if arena else "lab", CLIPS[index], "spark" if effects else "clean"]
			root.get_texture().get_image().save_png(output.path_join(name))
	print("AUDITION captures saved ", output)
	quit()



func _send_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame
	event = InputEventKey.new()
	event.keycode = code
	event.pressed = false
	root.push_input(event)
	await process_frame

func _verify_controls() -> void:
	await _send_key(KEY_2)
	assert(clip_index == 1)
	await _send_key(KEY_3)
	assert(clip_index == 2)
	await _send_key(KEY_4)
	assert(clip_index == 3)
	await _send_key(KEY_1)
	assert(clip_index == 0)
	await _send_key(KEY_E)
	assert(not effects)
	await _send_key(KEY_E)
	assert(effects)
	await _send_key(KEY_SPACE)
	assert(playback_paused)
	var held: float = elapsed
	await create_timer(0.1).timeout
	assert(elapsed == held)
	await _send_key(KEY_SPACE)
	assert(not playback_paused)
	await _send_key(KEY_C)
	assert(playback_paused and elapsed > 0.0)
	print("AUDITION viewport controls PASS clips, toggle, pause, resume, contact")
	quit()
