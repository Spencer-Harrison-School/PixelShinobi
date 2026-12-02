extends GutTest
## Unit tests for T-087 pixel-art resolution & advanced rendering pipeline.


func test_profile_experiment_defaults_and_clamping() -> void:
	var profile := VisualStyleProfile.new()
	assert_eq(profile.internal_resolution, Vector2i(960, 540))
	assert_almost_eq(profile.ortho_size, 11.0, 0.001)
	assert_false(profile.sharp_bilinear_enabled)
	assert_false(profile.supersample_2x_enabled)
	assert_false(profile.texel_snapping_enabled)
	assert_almost_eq(profile.texel_snap_density, 16.0, 0.001)
	assert_false(profile.hybrid_bloom_enabled)

	profile.texel_snap_density = 1.0
	assert_almost_eq(profile.texel_snap_density, 4.0, 0.001)
	profile.texel_snap_density = 200.0
	assert_almost_eq(profile.texel_snap_density, 64.0, 0.001)


func test_default_profile_resource_enables_kept_features_at_960_zoom_11() -> void:
	var profile: VisualStyleProfile = load("res://render/default_visual_style_profile.tres") as VisualStyleProfile
	assert_not_null(profile)
	assert_eq(profile.internal_resolution, Vector2i(960, 540))
	assert_almost_eq(profile.ortho_size, 11.0, 0.001)
	assert_true(profile.sharp_bilinear_enabled)
	assert_true(profile.supersample_2x_enabled)
	assert_true(profile.texel_snapping_enabled)
	assert_true(profile.hybrid_bloom_enabled)


func test_render_controller_supersample_and_sharp_bilinear() -> void:
	var profile := VisualStyleProfile.new()
	profile.internal_resolution = Vector2i(480, 270)
	profile.integer_scaling = true

	var rc := PixelRenderController.new()
	rc.style_profile = profile
	rc.size = Vector2(2560.0, 1440.0)
	add_child_autofree(rc)
	rc.update_display_layout()

	# Strict integer scale for 480x270 on 2560x1440 is 5x -> 2400x1350.
	assert_eq(rc.current_integer_scale, 5)
	assert_eq(rc.current_display_size, Vector2(2400.0, 1350.0))
	assert_eq(rc.get_world_viewport().size, Vector2i(480, 270))

	# Sharp-bilinear fills the full 2560x1440 display even at non-integer 5.33x.
	profile.sharp_bilinear_enabled = true
	rc.update_display_layout()
	assert_eq(rc.current_display_size, Vector2(2560.0, 1440.0))

	# 2x supersampling doubles the WorldViewport backing resolution.
	profile.supersample_2x_enabled = true
	rc.update_display_layout()
	assert_eq(rc.get_world_viewport().size, Vector2i(960, 540))


func test_hybrid_bloom_disables_low_res_viewport_glow() -> void:
	var profile := VisualStyleProfile.new()
	profile.bloom_enabled = true
	profile.hybrid_bloom_enabled = false

	var world_env := WorldEnvironment.new()
	world_env.environment = Environment.new()
	add_child_autofree(world_env)

	var ctrl := EnvironmentLightingController.new()
	ctrl.style_profile = profile
	ctrl.world_environment = world_env
	add_child_autofree(ctrl)

	assert_true(world_env.environment.glow_enabled, "Standard bloom uses viewport glow")

	profile.hybrid_bloom_enabled = true
	assert_false(world_env.environment.glow_enabled, "Hybrid bloom turns off low-res viewport glow")


func test_stylized_material_propagates_texel_snapping() -> void:
	var profile := VisualStyleProfile.new()
	profile.texel_snapping_enabled = true
	profile.texel_snap_density = 24.0

	var mat := StylizedMaterial.new()
	mat.apply_profile(profile)

	assert_eq(mat.get_shader_parameter("texel_snapping_enabled"), true)
	assert_almost_eq(float(mat.get_shader_parameter("texel_snap_density")), 24.0, 0.001)


func test_visual_settings_panel_cycles_480x270_and_exposes_toggles() -> void:
	var profile := VisualStyleProfile.new()
	profile.internal_resolution = Vector2i(640, 360)

	var panel := VisualSettingsPanel.new()
	add_child_autofree(panel)
	panel.bind_profile(profile)

	var keys: PackedStringArray = panel.get_toggle_keys()
	assert_true(keys.has("sharp_bilinear_enabled"))
	assert_true(keys.has("supersample_2x_enabled"))
	assert_false(keys.has("stepped_animation_enabled"))
	assert_true(keys.has("texel_snapping_enabled"))
	assert_true(keys.has("hybrid_bloom_enabled"))

	panel._on_toggle_resolution_pressed()
	assert_eq(profile.internal_resolution, Vector2i(480, 270))
	panel._on_toggle_resolution_pressed()
	assert_eq(profile.internal_resolution, Vector2i(320, 180))
	panel._on_toggle_resolution_pressed()
	assert_eq(profile.internal_resolution, Vector2i(640, 360))
