extends SceneTree
## T-116: load the existing Shader Lab or arena and insert a static comparison model.
## godot --path game -s <absolute path>/capture_comparison.gd -- --mesh=<glb> --out=<dir> [--arena]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var mesh_path: String = ""
	var out_dir: String = ""
	var arena: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--mesh="):
			mesh_path = arg.trim_prefix("--mesh=")
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg == "--arena":
			arena = true
	if mesh_path.is_empty() or out_dir.is_empty():
		push_error("Pass --mesh=<glb> and --out=<dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scene_path: String = "res://rooms/arena_main.tscn" if arena else "res://render/shader_lab.tscn"
	var scene: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(scene)
	for _i: int in 15:
		await process_frame
	var world: Node3D = scene.find_child("ArenaWorld" if arena else "LabWorld", true, false) as Node3D
	var original: Node3D
	if arena:
		var player: Node3D = world.find_child("Player", true, false) as Node3D
		player.process_mode = Node.PROCESS_MODE_DISABLED
		original = player.get_node("Visual/ShinobiMage") as Node3D
		player.position = Vector3(-1.0, 0.0, 0.0)
	else:
		original = (world as ShaderLabController).prepare_model_capture()
		original.position.x = -1.0
	var animation: AnimationPlayer = original.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation != null:
		animation.stop()
		animation.active = false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(mesh_path, state) != OK:
		push_error("Could not load comparison GLB")
		quit(1)
		return
	var candidate: Node3D = doc.generate_scene(state) as Node3D
	world.add_child(candidate)
	candidate.position = Vector3(1.0, 0.0, 0.0)
	var material := StylizedMaterial.new()
	material.base_color = Color(0.55, 0.55, 0.58)
	material.roughness = 0.85
	_clay(original, material)
	_clay(candidate, material)
	_label(world, "CURRENT", Vector3(-1.0, 2.15, 0.0))
	_label(world, "TRIPOSG (STATIC)", Vector3(1.0, 2.15, 0.0))
	var camera: PixelCameraController = scene.find_child("PixelCameraController", true, false) as PixelCameraController
	var rig: Node3D = camera.get_logical_rig()
	rig.set_process(false)
	rig.set_physics_process(false)
	rig.global_position = Vector3(0.0, 0.95, 0.0)
	if not arena:
		camera.style_profile.ortho_size = 4.6
	var ui: CanvasLayer = scene.find_child("UILayer", true, false) as CanvasLayer
	if ui != null:
		ui.visible = false
	var viewport: SubViewport = scene.find_child("WorldViewport", true, false) as SubViewport
	for _i: int in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix: String = "arena" if arena else "shader_lab"
	viewport.get_texture().get_image().save_png(out_dir.path_join(prefix + "_comparison.png"))
	print("T-116 captured ", prefix, " comparison")
	scene.queue_free()
	for _i: int in 8:
		await process_frame
	quit(0)


func _clay(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for child: Node in node.get_children():
		_clay(child, material)


func _label(parent_node: Node3D, text: String, location: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = location
	label.pixel_size = 0.0025
	label.font_size = 36
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	parent_node.add_child(label)
