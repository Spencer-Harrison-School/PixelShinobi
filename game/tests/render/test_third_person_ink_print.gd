extends GutTest


func test_ink_profile_and_render_comparison_preserve_perspective() -> void:
	var profile: VisualStyleProfile = load("res://render/ink_print_visual_style_profile.tres").duplicate() as VisualStyleProfile
	assert_true(profile.third_person_enabled)
	assert_true(profile.native_resolution_enabled)
	assert_true(profile.ink_print_enabled)
	var renderer := PixelRenderController.new()
	renderer.style_profile = profile
	add_child_autofree(renderer)
	await wait_process_frames(2)
	assert_eq(renderer.get_screentone_material().shader.resource_path, "res://render/shaders/ink_print_post.gdshader")
	profile.apply_render_preset(true)
	assert_true(profile.third_person_enabled)
	assert_false(profile.ink_print_enabled)
	assert_false(renderer.is_screentone_active())
	profile.apply_render_preset(false)
	assert_true(profile.third_person_enabled)
	assert_eq(renderer.get_screentone_material().shader.resource_path, "res://render/shaders/manga_screentone_post.gdshader")


func test_camera_orbit_clamps_pitch_and_movement_uses_same_yaw() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	add_child_autofree(viewport)
	var player := (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.enable_player_input = false
	viewport.add_child(player)
	var camera := ThirdPersonCamera.new()
	camera.style_profile = load("res://render/ink_print_visual_style_profile.tres").duplicate() as VisualStyleProfile
	camera.follow_target = player
	viewport.add_child(camera)
	camera.make_current()
	camera.rotate_orbit(Vector2(-PI * 0.5, 50.0))
	camera.update_camera_transform()
	assert_eq(camera.projection, Camera3D.PROJECTION_PERSPECTIVE)
	assert_false(camera.is_snap_enabled())
	assert_almost_eq(camera.orbit_pitch, deg_to_rad(camera.maximum_pitch), 0.0001)
	assert_almost_eq(player.movement_camera_yaw(), camera.orbit_yaw, 0.0001)
	player.enable_player_input = true
	Input.action_press("move_up")
	assert_almost_eq(player.melee_direction(), Vector3.LEFT, Vector3.ONE * 0.001)
	Input.action_release("move_up")
	player.enable_player_input = false
	assert_false(camera.can_orbit())
	camera.style_profile.third_person_enabled = false
	camera.update_camera_transform()
	assert_eq(camera.projection, Camera3D.PROJECTION_ORTHOGONAL)
	assert_eq(player.movement_camera_yaw(), player.control_yaw)


func test_camera_sphere_sweep_stops_before_room_wall() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	add_child_autofree(viewport)
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.0, 5.0, 0.5)
	collision.shape = shape
	wall.add_child(collision)
	wall.position = Vector3(0.0, 1.0, 2.0)
	viewport.add_child(wall)
	var camera := ThirdPersonCamera.new()
	viewport.add_child(camera)
	await wait_physics_frames(3)
	var safe_distance: float = camera.unobstructed_distance(Vector3.UP, Vector3(0.0, 0.0, 5.0))
	assert_lt(safe_distance, 1.8)
	assert_gt(safe_distance, 1.2)
	wall.queue_free()
	await wait_physics_frames(3)
	assert_almost_eq(camera.unobstructed_distance(Vector3.UP, Vector3(0.0, 0.0, 5.0)), 5.0, 0.001)


func test_mouse_orbit_uses_display_delta_and_capture_click_is_suppressed() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	add_child_autofree(viewport)
	var player := (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	viewport.add_child(player)
	var camera := ThirdPersonCamera.new()
	camera.style_profile = load("res://render/ink_print_visual_style_profile.tres").duplicate() as VisualStyleProfile
	camera.follow_target = player
	viewport.add_child(camera)
	camera.make_current()
	camera.set_physics_process(false)
	player.set_physics_process(false)
	camera.capture_mouse()
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(2.0, 0.0)
	motion.screen_relative = Vector2(10.0, 0.0)
	camera.apply_mouse_look(motion)
	assert_almost_eq(camera.orbit_yaw, -10.0 * camera.mouse_sensitivity, 0.0001)
	camera.release_mouse()
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	camera._unhandled_input(click)
	assert_true(camera.blocks_primary_click())
	Input.action_press(GameInput.LIGHT)
	player._poll_combat_inputs()
	assert_eq(player.state, PlayerController.State.MOVE, "The recapture click cannot start an attack")
	Input.action_release(GameInput.LIGHT)
	camera._physics_process(0.0)
	assert_false(camera.blocks_primary_click())
	camera.release_mouse()


func test_rigged_enemy_profile_refreshes_telegraph_palette_cache() -> void:
	var enemy := (load("res://actors/enemies/sparring_partner.tscn") as PackedScene).instantiate() as SparringPartner
	enemy.definition = load("res://data/enemies/grunt.tres") as EnemyDef
	add_child_autofree(enemy)
	var profile: VisualStyleProfile = load("res://render/ink_print_visual_style_profile.tres").duplicate() as VisualStyleProfile
	enemy.apply_style_profile(profile)
	var coat: StylizedMaterial = enemy._renderer.get_slot_material("outer_robe")
	assert_eq(enemy._base_slots["outer_robe"]["base"], coat.base_color)
	var markings: StylizedMaterial = enemy._renderer.get_slot_material("markings")
	assert_eq(markings.emission_intensity, 0.0)
	profile.apply_render_preset(false)
	enemy.apply_style_profile(profile)
	assert_gt(enemy._base_slots["markings"]["intensity"], 0.0)
