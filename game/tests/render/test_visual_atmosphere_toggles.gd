extends GutTest
## Automated tests for T-026 atmospheric lighting, shaders, material toggles,
## EnvironmentLightingController wiring, and VisualSettingsPanel interaction.


func test_environment_controller_toggles_all_atmosphere_and_lighting_features() -> void:
	var root := Node3D.new()
	add_child_autofree(root)

	var world_env := WorldEnvironment.new()
	world_env.environment = Environment.new()
	root.add_child(world_env)

	var key_light := DirectionalLight3D.new()
	root.add_child(key_light)

	var local_lights := Node3D.new()
	var lantern := OmniLight3D.new()
	lantern.shadow_enabled = true
	local_lights.add_child(lantern)
	root.add_child(local_lights)

	var baked_root := Node3D.new()
	root.add_child(baked_root)

	var mist_root := Node3D.new()
	root.add_child(mist_root)

	var dist_root := Node3D.new()
	root.add_child(dist_root)

	var water_root := Node3D.new()
	root.add_child(water_root)

	var mat := StylizedMaterial.new()
	mat.wetness_amount = 0.8
	mat.emission_intensity = 4.0
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = BoxMesh.new()
	floor_mesh.material_override = mat
	root.add_child(floor_mesh)

	var profile := VisualStyleProfile.new()
	var ctrl := EnvironmentLightingController.new()
	ctrl.style_profile = profile
	ctrl.world_environment = world_env
	ctrl.key_light = key_light
	ctrl.material_root = root
	ctrl.local_lights_root = local_lights
	ctrl.baked_lighting_root = baked_root
	ctrl.volumetric_mist_root = mist_root
	ctrl.distortion_root = dist_root
	ctrl.water_root = water_root
	root.add_child(ctrl)

	var env: Environment = world_env.environment
	assert_true(env.ssao_enabled, "SSAO enabled by default")
	assert_true(env.ssr_enabled, "SSR enabled by default")
	assert_true(env.volumetric_fog_enabled, "Volumetric fog enabled by default")
	assert_true(env.fog_enabled, "Distance fog enabled by default")
	assert_true(env.glow_enabled, "Restrained HDR bloom enabled by default")
	assert_true(env.sdfgi_enabled, "SDFGI enabled by default")
	assert_true(env.ssil_enabled, "SSIL enabled by default")
	assert_true(key_light.shadow_enabled, "Directional shadows enabled by default")
	assert_true(lantern.shadow_enabled, "Local shadow-casting light enabled by default")
	assert_true(local_lights.visible and baked_root.visible and mist_root.visible and dist_root.visible and water_root.visible)
	assert_true(bool(mat.get_shader_parameter("hue_shift_enabled")))
	assert_true(bool(mat.get_shader_parameter("quantized_lighting_enabled")))
	assert_true(bool(mat.get_shader_parameter("wet_surfaces_enabled")))
	assert_true(bool(mat.get_shader_parameter("emissions_enabled")))

	# Toggle every feature OFF via profile and verify live updates.
	profile.ao_enabled = false
	profile.ssr_enabled = false
	profile.volumetric_fog_enabled = false
	profile.fog_enabled = false
	profile.bloom_enabled = false
	profile.indirect_light_enabled = false
	profile.dynamic_shadows_enabled = false
	profile.local_lights_enabled = false
	profile.baked_lighting_enabled = false
	profile.screen_space_distortion_enabled = false
	profile.water_enabled = false
	profile.hue_shift_enabled = false
	profile.quantized_lighting_enabled = false
	profile.wet_surfaces_enabled = false
	profile.emissions_enabled = false

	assert_false(env.ssao_enabled, "SSAO toggles off")
	assert_false(env.ssr_enabled, "SSR toggles off")
	assert_false(env.volumetric_fog_enabled, "Volumetric fog toggles off")
	assert_false(env.fog_enabled, "Distance fog toggles off")
	assert_false(env.glow_enabled, "Bloom toggles off")
	assert_false(env.sdfgi_enabled, "SDFGI toggles off")
	assert_false(env.ssil_enabled, "SSIL toggles off")
	assert_false(key_light.shadow_enabled, "Directional shadows toggle off")
	assert_false(lantern.shadow_enabled, "Local light shadows toggle off")
	assert_false(local_lights.visible, "Local lights root toggles off")
	assert_false(baked_root.visible, "Baked lighting root toggles off")
	assert_false(mist_root.visible, "Volumetric mist root toggles off")
	assert_false(dist_root.visible, "Screen-space distortion root toggles off")
	assert_false(water_root.visible, "Water root toggles off")
	assert_false(bool(mat.get_shader_parameter("hue_shift_enabled")))
	assert_false(bool(mat.get_shader_parameter("quantized_lighting_enabled")))
	assert_false(bool(mat.get_shader_parameter("wet_surfaces_enabled")))
	assert_false(bool(mat.get_shader_parameter("emissions_enabled")))
	# Hue-shift off neutralizes key light color channels.
	assert_almost_eq(key_light.light_color.r, key_light.light_color.b, 0.001, "Key light becomes neutral grey when hue shift is OFF")

	# Re-enabling dynamic shadows restores lantern shadow flag.
	profile.dynamic_shadows_enabled = true
	assert_true(lantern.shadow_enabled, "Shadow-casting local light restores shadow_enabled on re-enable")


func test_visual_settings_panel_toggles_all_keys_and_batch_presets() -> void:
	var profile := VisualStyleProfile.new()
	var panel := VisualSettingsPanel.new()
	add_child_autofree(panel)
	panel.bind_profile(profile)

	var keys: PackedStringArray = panel.get_toggle_keys()
	assert_true(keys.size() >= 18, "Visual settings panel exposes all requested visual techniques")
	assert_false(panel.is_panel_open(), "Panel starts collapsed cleanly")

	panel.toggle_panel()
	assert_true(panel.is_panel_open(), "toggle_panel opens drawer")

	panel.set_all_enabled(false)
	for key: String in keys:
		assert_false(bool(profile.get(key)), "All OFF disables %s" % key)

	panel.set_toggle("ssr_enabled", true)
	panel.set_toggle("volumetric_fog_enabled", true)
	assert_true(profile.ssr_enabled, "Single toggle enables SSR")
	assert_true(profile.volumetric_fog_enabled, "Single toggle enables volumetric fog")

	panel.set_all_enabled(true)
	for key: String in keys:
		assert_true(bool(profile.get(key)), "All ON enables %s" % key)


func test_arena_showcase_props_builds_all_visual_roots_and_shaders() -> void:
	var props := ArenaShowcaseProps.new()
	add_child_autofree(props)

	assert_not_null(props.architecture_root, "Architecture root built")
	assert_not_null(props.local_lights_root, "Local lights root built")
	assert_not_null(props.baked_lighting_root, "Baked lighting root built")
	assert_not_null(props.volumetric_mist_root, "Volumetric mist root built")
	assert_not_null(props.distortion_root, "Screen-space distortion root built")
	assert_not_null(props.water_root, "Water canals root built")
	assert_true(props.water_root.get_child_count() >= 2, "Two water canal meshes created")
	assert_true(props.volumetric_mist_root.get_child_count() >= 4, "FogVolumes + base OmniLights created")
	assert_true(props.distortion_root.get_child_count() >= 6, "Heat-haze & arcane distortion plumes created")
	assert_true(props.baked_lighting_root.get_child_count() >= 5, "ReflectionProbe + baked bounce fills created")
