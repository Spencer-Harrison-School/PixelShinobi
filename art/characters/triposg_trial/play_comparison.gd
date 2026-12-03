extends SceneTree
## T-116: run the existing arena or Shader Lab. F8 swaps geometry on the same live rig.
## godot --path game -s <this file> -- [--lab] [--current] [--qa=<output directory>]

const CANDIDATE_PATH: String = "res://actors/player/model/triposg_trial/ronin_triposg_rigged.glb"
var _scene: Node
var _lab: ShaderLabController
var _player: PlayerController
var _bindings: Array[Dictionary] = []
var _candidate_mesh: Mesh
var _candidate_skin: Skin
var _candidate_skeleton: Skeleton3D
var _candidate_root: Node3D
var _label: Label
var _candidate: bool = true
var _held: bool = false
var _qa_dir: String = ""


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var lab_mode: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--lab":
			lab_mode = true
		elif arg == "--current":
			_candidate = false
		elif arg.begins_with("--qa="):
			_qa_dir = arg.trim_prefix("--qa=")
	_scene = (load("res://render/shader_lab.tscn" if lab_mode else "res://rooms/arena_main.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for _i: int in 15:
		await process_frame
	_candidate_root = (load(CANDIDATE_PATH) as PackedScene).instantiate() as Node3D
	_candidate_skeleton = _find_skeleton(_candidate_root)
	var candidate_instance: MeshInstance3D = _find_skinned_mesh(_candidate_root)
	assert(candidate_instance != null and _candidate_skeleton != null, "Candidate must be skinned")
	_candidate_mesh = candidate_instance.mesh
	_candidate_skin = candidate_instance.skin
	if lab_mode:
		_lab = _scene.find_child("LabWorld", true, false) as ShaderLabController
		_player = _lab._combat_preview.player
		_bind(_lab._shinobi_instance, _lab.nature_renderer)
		_bind(_player.shinobi_model, _player.nature_renderer)
	else:
		_player = _scene.find_child("Player", true, false) as PlayerController
		_bind(_player.shinobi_model, _player.nature_renderer)
	_candidate_root.free()
	_candidate_root = null
	_candidate_skeleton = null
	var layer := CanvasLayer.new()
	layer.layer = 100
	_scene.add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20.0, 8.0)
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(_label)
	_set_candidate(_candidate)
	process_frame.connect(_poll_toggle)
	if not _qa_dir.is_empty():
		await _qa(lab_mode)


func _bind(model: Node3D, renderer: ShinobiNatureRenderer) -> void:
	var instance: MeshInstance3D = _find_skinned_mesh(model)
	var skeleton: Skeleton3D = _find_skeleton(model)
	assert(instance != null and skeleton != null)
	# The artifact retains the source's inverse binds, but remap indices explicitly by name.
	var skin: Skin = _candidate_skin.duplicate() as Skin
	for index: int in skin.get_bind_count():
		var bone_name: StringName = skin.get_bind_name(index)
		if bone_name.is_empty():
			bone_name = _candidate_skeleton.get_bone_name(skin.get_bind_bone(index))
		var live_bone: int = skeleton.find_bone(bone_name)
		assert(live_bone >= 0, "Missing bone: %s" % bone_name)
		assert(_candidate_skeleton.get_bone_rest(_candidate_skeleton.find_bone(bone_name)).is_equal_approx(skeleton.get_bone_rest(live_bone)), "Rest mismatch: %s" % bone_name)
		skin.set_bind_bone(index, live_bone)
		skin.set_bind_name(index, bone_name)
	_bindings.append({"root": model, "instance": instance, "skeleton": skeleton,
		"renderer": renderer, "original_mesh": instance.mesh, "original_skin": instance.skin,
		"candidate_skin": skin})
	print("T-116 bound ", model.get_path(), " bones=", skeleton.get_bone_count(), " skin binds=", skin.get_bind_count())


func _set_candidate(enabled: bool) -> void:
	_candidate = enabled
	if _lab != null:
		assert(_lab.set_player_model(1 if enabled else 0))
		_label.text = "F8 / Player selector: %s" % ("TRIPOSG" if enabled else "CURRENT PLAYER")
		return
	for binding: Dictionary in _bindings:
		var renderer: ShinobiNatureRenderer = binding["renderer"] as ShinobiNatureRenderer
		var appearance: Nature = renderer.nature
		var instance: MeshInstance3D = binding["instance"] as MeshInstance3D
		# Restore before the swap so bind_model never writes old surface indices on the new mesh.
		renderer.bind_model(null)
		for surface: int in instance.get_surface_override_material_count():
			instance.set_surface_override_material(surface, null)
		instance.mesh = _candidate_mesh if enabled else binding["original_mesh"] as Mesh
		instance.skin = binding["candidate_skin"] as Skin if enabled else binding["original_skin"] as Skin
		renderer.bind_model(binding["root"] as Node3D)
		if appearance != null:
			renderer.apply_nature(appearance)
	_label.text = "F8: switch model  |  %s  |  Same rig, animations, combat and tool mounts" % ("TRIPOSG" if enabled else "CURRENT PLAYER")
	print("T-116 model: ", "TripoSG" if enabled else "current", " clip=", _player.animator.current_animation_name())


func _poll_toggle() -> void:
	if _lab != null:
		_candidate = _lab.get_player_model() == 1
		_label.text = "F8 / Player selector: %s" % ("TRIPOSG" if _candidate else "CURRENT PLAYER")
		return
	var pressed: bool = Input.is_physical_key_pressed(KEY_F8)
	if pressed and not _held:
		_set_candidate(not _candidate)
	_held = pressed


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var result: Skeleton3D = _find_skeleton(child)
		if result != null:
			return result
	return null


func _find_skinned_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).skin != null:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var result: MeshInstance3D = _find_skinned_mesh(child)
		if result != null:
			return result
	return null


func _frames(count: int) -> void:
	for _i: int in count:
		await physics_frame
	await process_frame


func _pair(name: String) -> void:
	paused = true
	var before: StringName = _player.animator.current_animation_name()
	var skeleton: Skeleton3D = _bindings[-1]["skeleton"] as Skeleton3D
	var poses: Array[Transform3D] = []
	for index: int in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_pose(index))
	var viewport: SubViewport = _scene.find_child("WorldViewport", true, false) as SubViewport
	for candidate: bool in [false, true]:
		_set_candidate(candidate)
		assert(_player.animator.current_animation_name() == before)
		for index: int in skeleton.get_bone_count():
			assert(skeleton.get_bone_pose(index).is_equal_approx(poses[index]), "Toggle changed pose")
		for _i: int in 3:
			await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(_qa_dir.path_join(name + ("_triposg.png" if candidate else "_current.png")))
		var image: Image = viewport.get_texture().get_image()
		var camera: Camera3D = _scene.find_child("PixelCameraController", true, false) as Camera3D
		var center: Vector2i = Vector2i(camera.unproject_position(_player.global_position + Vector3.UP * 0.95))
		var region: Rect2i = Rect2i(center - Vector2i(150, 150), Vector2i(300, 300)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		var detail: Image = image.get_region(region)
		detail.resize(600, 600, Image.INTERPOLATE_NEAREST)
		detail.save_png(_qa_dir.path_join(name + ("_triposg_detail.png" if candidate else "_current_detail.png")))
	paused = false
	print("T-116 QA pair ", name, " clip=", before)


func _qa(lab_mode: bool) -> void:
	DirAccess.make_dir_recursive_absolute(_qa_dir)
	if lab_mode:
		_lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
		_lab._combat_preview.target_attacks = false
		_lab._combat_preview.set_distance(2.0)
	_player.max_health = 100000.0
	_player.health = _player.max_health
	# Deterministic inspection only: manual launcher keeps normal enemy AI.
	for enemy: Node in get_nodes_in_group(&"enemies"):
		enemy.set_physics_process(false)
	await _frames(12)
	await _pair("idle")
	Input.action_press(&"move_right")
	await _frames(24)
	await _pair("run")
	Input.action_release(&"move_right")
	await _frames(30)
	_player.facing = Vector3(0.0, 0.0, 1.0)
	assert(_player.trigger_light_attack())
	await _frames(9)
	await _pair("kick")
	await _frames(60)
	assert(_player.start_dash())
	await _frames(4)
	await _pair("dash")
	await _frames(60)
	_player.set_ninja_tool(&"sword")
	assert(_player.trigger_tool_link())
	await _frames(10)
	await _pair("sword")
	await _frames(90)
	Input.action_press(GameInput.WEAVE_KEY)
	await _frames(12)
	await _pair("weave")
	Input.action_release(GameInput.WEAVE_KEY)
	await _frames(12)
	print("T-116 QA COMPLETE: model swaps preserved all live bone poses and current clips")
	_set_candidate(false)
	_bindings.clear()
	_candidate_mesh = null
	_candidate_skin = null
	_scene.queue_free()
	for _i: int in 8:
		await process_frame
	quit(0)
