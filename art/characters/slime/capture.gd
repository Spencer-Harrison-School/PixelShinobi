extends SceneTree
## Loads the two approved scenes and checks the actual slime adapter.
var folder: String

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i: int in range(count):
		await process_frame

func _image(name: String) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name))

func _run() -> void:
	folder = ProjectSettings.globalize_path("res://../art/characters/slime/evidence")
	DirAccess.make_dir_recursive_absolute(folder)
	var lab: Node = load("res://render/shader_lab.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	await _frames(40)
	var controller: ShaderLabController = lab.get_node("WorldViewport/LabWorld")
	controller.set_model_mode(ShaderLabController.ModelMode.SLIMES)
	controller.set_ui_visible(false)
	var camera: ThirdPersonCamera = controller.camera_controller as ThirdPersonCamera
	camera.arm_length = 6.5
	camera.focus_height = 0.6
	camera.orbit_pitch = 0.25
	await _image("01_lab_front.png")
	camera.orbit_yaw = 0.8
	await _image("02_lab_angle.png")
	var geometry: ArrayMesh = (controller._slime_previews[0].body.get_child(0) as MeshInstance3D).mesh as ArrayMesh
	var arrays: Array = geometry.surface_get_arrays(0)
	for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		assert(normal.is_finite() and absf(normal.length() - 1.0) < 0.001)
	for preview: SlimeVisual in controller._slime_previews:
		assert(absf(preview.body.scale.x * preview.body.scale.y * preview.body.scale.z - 1.0) < 0.001)
	print("SLIME geometry PASS finite unit normals, volume-preserving scale triangles=", (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	controller._is_playing = false
	var slime: SlimeVisual = controller._slime_previews[0]
	var before: float = slime.clock
	await _frames(8)
	assert(slime.clock == before, "Lab playback pause did not stop slime")
	controller._is_playing = true
	controller._slime_previews[1].position = Vector3(0.5, 0.0, 0.2)
	controller._slime_previews[2].position = Vector3(0.0, 0.0, -0.2)
	await _image("03_lab_overlap.png")
	camera.orbit_yaw = -0.8
	await _image("04_lab_overlap_reverse.png")
	lab.queue_free()
	await _frames(4)
	var arena: Node = load("res://rooms/arena_main.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await _frames(55)
	var enemies: Array[Node] = get_nodes_in_group("enemies")
	assert(not enemies.is_empty())
	var enemy: Slime = enemies[0] as Slime
	assert(enemy != null, "Arena still spawns humanoids")
	assert(enemy.jelly != null)
	await _image("05_arena.png")
	enemy.time_scale_channel.set_rate(&"slime_capture", 0.0)
	before = enemy.jelly.clock
	await _frames(12)
	assert(enemy.jelly.clock == before, "Local hit stop did not freeze jelly")
	enemy.time_scale_channel.clear(&"slime_capture")
	enemy.take_hit(Hit.make(1.0, Vector3.ZERO, [], null))
	await _frames(10)
	assert(enemy.health < enemy.definition.max_health)
	print("SLIME PASS colors=3 lab_pause local_hit_stop arena_spawn damage mesh_vertices=", (enemy.jelly.body.get_child(0) as MeshInstance3D).mesh.surface_get_array_len(0))
	await _image("06_arena_reaction.png")
	quit()
