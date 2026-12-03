extends GutTest


func test_native_resize_input_and_return_to_pixel() -> void:
	var host := Control.new()
	host.size = Vector2(1280, 720)
	add_child_autofree(host)
	var profile: VisualStyleProfile = load("res://render/soft_cel_visual_style_profile.tres").duplicate() as VisualStyleProfile
	var renderer := PixelRenderController.new()
	renderer.style_profile = profile
	host.add_child(renderer)
	renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await wait_process_frames(2)
	renderer.update_display_layout()
	assert_eq(renderer.get_internal_resolution(), Vector2i(1280, 720))
	assert_eq(renderer.world_viewport.size, Vector2i(1280, 720))
	assert_eq(renderer.world_viewport.msaa_3d, Viewport.MSAA_4X)
	assert_eq(renderer.screen_to_world_viewport_pos(Vector2(640, 360)), Vector2(640, 360))
	assert_false(renderer.is_screentone_active())
	host.size = Vector2(1111, 777)
	await wait_process_frames(2)
	renderer.update_display_layout()
	assert_eq(renderer.world_viewport.size, Vector2i(1111, 777))
	assert_eq(renderer.screen_to_world_viewport_pos(Vector2(555.5, 388.5)), Vector2(555.5, 388.5))
	profile.apply_render_preset(false)
	assert_eq(renderer.get_internal_resolution(), Vector2i(960, 540))
	assert_eq(renderer.world_viewport.msaa_3d, Viewport.MSAA_DISABLED)
	assert_true(renderer.is_screentone_active())
	profile.apply_render_preset(true)
	assert_eq(renderer.world_viewport.size, Vector2i(1111, 777))
	assert_eq(renderer.world_viewport.msaa_3d, Viewport.MSAA_4X)


func test_preset_preserves_camera_and_propagates_both_shader_variants() -> void:
	var profile := VisualStyleProfile.new()
	profile.ortho_size = 7.0
	profile.camera_pitch_degrees = 45.0
	profile.apply_render_preset(true)
	assert_eq(profile.ortho_size, 7.0)
	assert_eq(profile.camera_pitch_degrees, 45.0)
	for double_sided: bool in [false, true]:
		var material := StylizedMaterial.new()
		material.double_sided = double_sided
		material.apply_profile(profile)
		assert_almost_eq(float(material.get_shader_parameter("light_band_softness")), 0.065, 0.0001)
		assert_eq(int(material.get_shader_parameter("direct_light_bands")), 3)
		profile.apply_render_preset(false)
		material.apply_profile(profile)
		assert_eq(float(material.get_shader_parameter("light_band_softness")), 0.0)
		profile.apply_render_preset(true)


func test_resolution_choice_keeps_soft_cel_identity_and_allows_reselection() -> void:
	var panel := VisualSettingsPanel.new()
	var profile: VisualStyleProfile = load("res://render/soft_cel_visual_style_profile.tres").duplicate() as VisualStyleProfile
	add_child_autofree(panel)
	panel.bind_profile(profile)
	profile.native_resolution_enabled = false
	assert_eq(panel._render_preset.selected, 0, "Resolution changes retain the current shading preset")
	assert_true(panel._render_preset.allow_reselect)
	panel._render_preset.item_selected.emit(0)
	assert_true(profile.native_resolution_enabled, "Reselecting Soft cel restores native rendering")
	panel._render_preset.item_selected.emit(1)
	assert_eq(panel._render_preset.selected, 1)
	assert_eq(profile.light_band_softness, 0.0)
