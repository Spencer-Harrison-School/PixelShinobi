extends SceneTree
## T-116: exercise the normal Shader Lab's Player selector, keyboard and review UI.

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for _i: int in 15:
		await process_frame
	var lab: ShaderLabController = scene.find_child("LabWorld", true, false) as ShaderLabController
	var selector: OptionButton = scene.find_child("PlayerModelOption", true, false) as OptionButton
	assert(selector != null and selector.item_count == 2 and selector.selected == 0)
	assert(lab.get_player_model() == 0)
	var player: PlayerController = lab._combat_preview.player
	var animator: PlayerAnimator = player.animator
	var skeleton: Skeleton3D = animator._skeleton
	var mount: ToolMount = animator.tool_mount
	var base_mesh: MeshInstance3D = lab._player_model_mesh(player.shinobi_model)
	var original: Mesh = base_mesh.mesh
	var before: StringName = animator.current_animation_name()
	var poses: Array[Transform3D] = []
	for bone: int in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_pose(bone))
	selector.item_selected.emit(1)
	assert(lab.get_player_model() == 1 and selector.selected == 1)
	assert(base_mesh.mesh != original)
	assert(player.animator == animator and animator._skeleton == skeleton and animator.tool_mount == mount)
	assert(animator.current_animation_name() == before)
	for bone: int in skeleton.get_bone_count():
		assert(skeleton.get_bone_pose(bone).is_equal_approx(poses[bone]))
	var event := InputEventKey.new()
	event.keycode = KEY_F8
	event.pressed = true
	lab._unhandled_input(event)
	assert(lab.get_player_model() == 0 and selector.selected == 0 and base_mesh.mesh == original)
	# Modes, shader targets and nature changes used to expose stale surface caches.
	for mode: int in [0, 1, 2, 3, 4, 5, 6, 0]:
		lab.set_model_mode(mode)
		for target: int in [0, 1, 2, 3]:
			lab.set_target_mode(target)
			selector.item_selected.emit(1)
			lab._apply_nature_index((mode + target) % 3)
			selector.item_selected.emit(0)
			assert(lab.get_player_model() == 0 and base_mesh.mesh == original)
	lab.set_review_active(true)
	lab.review().select_clip(&"run")
	lab.review().time = 0.1
	lab.review().apply_pose()
	var review_time: float = lab.review().time
	selector.item_selected.emit(1)
	assert(lab.review().active and is_equal_approx(lab.review().time, review_time))
	for ghost: Node3D in lab.review()._ghosts:
		assert(lab._player_model_mesh(ghost).mesh.get_surface_count() == base_mesh.mesh.get_surface_count())
	selector.item_selected.emit(0)
	assert(is_equal_approx(lab.review().time, review_time))
	lab.set_review_active(false)
	lab.play_animation_clip(&"idle")
	lab.set_target_mode(ShaderLabController.TargetMode.ATTACK_ARC_ONLY)
	selector.item_selected.emit(1)
	for _i: int in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("C:/Users/Spenc/Projects/PixelMages-T116/art/characters/triposg_trial/output/native_lab_selector.png")
	print("T-116 NATIVE LAB PASS: dropdown, F8, all modes/targets, natures and review ghosts; live poses preserved")
	scene.queue_free()
	for _i: int in 8:
		await process_frame
	quit(0)
