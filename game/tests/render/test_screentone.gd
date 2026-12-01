extends GutTest
## T-112: manga screentone post-process: on by default, runs inside the world SubViewport (not
## the native UI), follows VisualStyleProfile live, and is toggleable in the Lab and arena.

const DEFAULT_PROFILE: VisualStyleProfile = preload("res://render/default_visual_style_profile.tres")


func _renderer(profile: VisualStyleProfile) -> PixelRenderController:
	var renderer := PixelRenderController.new()
	renderer.style_profile = profile
	add_child_autofree(renderer)
	return renderer


func test_on_by_default_with_subtle_tuning() -> void:
	var profile := VisualStyleProfile.new()
	assert_true(profile.screentone_enabled)
	assert_true(DEFAULT_PROFILE.screentone_enabled, "the shipped profile uses it")
	assert_lt(profile.screentone_tone_strength, 0.5, "blended over the scene, not replacing it")
	assert_lt(profile.screentone_pattern_strength, 0.5)
	assert_lt(profile.screentone_outline_strength, 0.5)


func test_pass_lives_in_the_world_viewport_and_follows_the_profile() -> void:
	var profile: VisualStyleProfile = VisualStyleProfile.new()
	var renderer := _renderer(profile)
	await wait_process_frames(2)
	var layer: CanvasLayer = renderer.get_screentone_layer()
	assert_not_null(layer)
	assert_eq(layer.get_parent(), renderer.get_world_viewport(), "tones the world at internal resolution")
	assert_ne(layer.get_parent(), renderer.get_ui_layer())
	assert_true(renderer.is_screentone_active())
	var material: ShaderMaterial = renderer.get_screentone_material()
	assert_eq(material.shader.resource_path, "res://render/shaders/manga_screentone_post.gdshader")
	assert_almost_eq(float(material.get_shader_parameter("tone_strength")), profile.screentone_tone_strength, 0.0001)
	assert_eq(int(material.get_shader_parameter("pattern")), profile.screentone_pattern)
	profile.screentone_pattern_strength = 0.6
	profile.screentone_pattern = 2
	assert_almost_eq(float(material.get_shader_parameter("pattern_strength")), 0.6, 0.0001, "live update")
	assert_eq(int(material.get_shader_parameter("pattern")), 2)
	profile.supersample_2x_enabled = true
	assert_almost_eq(float(material.get_shader_parameter("pixel_scale")), 2.0, 0.0001)


func test_toggle_turns_the_pass_off_and_on() -> void:
	var profile: VisualStyleProfile = VisualStyleProfile.new()
	var renderer := _renderer(profile)
	await wait_process_frames(2)
	profile.screentone_enabled = false
	assert_false(renderer.is_screentone_active())
	profile.screentone_enabled = true
	assert_true(renderer.is_screentone_active())


func test_disabled_profile_builds_nothing() -> void:
	var profile: VisualStyleProfile = VisualStyleProfile.new()
	profile.screentone_enabled = false
	var renderer := _renderer(profile)
	await wait_process_frames(2)
	assert_null(renderer.get_screentone_layer())
	assert_false(renderer.is_screentone_active())


func test_lab_and_arena_expose_the_toggle() -> void:
	var lab_props: Array = ShaderLabController.EXPERIMENT_TOGGLES.map(func(item: Dictionary) -> String: return String(item["prop"]))
	assert_has(lab_props, "screentone_enabled")
	var arena_props: Array = []
	for section: Dictionary in VisualSettingsPanel.TOGGLE_SECTIONS:
		for item: Dictionary in section["items"]:
			arena_props.append(String(item["prop"]))
	assert_has(arena_props, "screentone_enabled")
