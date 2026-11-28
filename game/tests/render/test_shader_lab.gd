extends GutTest
## Automated tests for T-027 ShaderHotReloader and ShaderLabController.


func test_hot_reloader_discovers_lab_shaders_and_reloads_on_file_edit() -> void:
	var reloader := ShaderHotReloader.new()
	add_child_autofree(reloader)

	var found: PackedStringArray = reloader.discover_lab_shaders()
	assert_true(found.has("res://render/shaders/lab/attack_chakra_surge.gdshader"), "Discovers starter body attack shader")
	assert_true(found.has("res://render/shaders/lab/attack_chakra_slash.gdshader"), "Discovers starter slash arc shader")

	# Write a temporary shader in user:// and verify live content hot-reload.
	var tmp_path := "user://t027_hot_reload_test.gdshader"
	var src_v1 := "shader_type spatial;\nuniform float test_gain = 1.0;\nvoid fragment() { ALBEDO = vec3(test_gain); }\n"
	var src_v2 := "shader_type spatial;\nuniform float test_gain = 2.5;\nvoid fragment() { ALBEDO = vec3(test_gain, 0.5, 0.2); }\n"

	var f1 := FileAccess.open(tmp_path, FileAccess.WRITE)
	assert_not_null(f1, "Opens temporary shader for writing")
	f1.store_string(src_v1)
	f1.close()

	var mat := ShaderMaterial.new()
	var sh: Shader = reloader.bind_material(tmp_path, mat)
	assert_not_null(sh, "Creates live Shader object")
	assert_eq(mat.shader, sh, "Binds live shader onto material")
	assert_true(sh.code.contains("test_gain = 1.0"), "Loads initial shader source")

	var reloaded_paths: Array[String] = []
	reloader.shader_reloaded.connect(func(p: String, _s: Shader, _ts: String) -> void: reloaded_paths.append(p))

	var f2 := FileAccess.open(tmp_path, FileAccess.WRITE)
	f2.store_string(src_v2)
	f2.close()

	reloader.check_for_changes()
	assert_eq(reloaded_paths.size(), 1, "Detects edit on disk and emits shader_reloaded")
	assert_true(sh.code.contains("test_gain = 2.5"), "Updates Shader.code live without replacing instance")
	assert_eq(mat.shader, sh, "Bound ShaderMaterial keeps updated Shader")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func test_shader_lab_scene_loads_and_switches_modes_and_animations() -> void:
	var packed: PackedScene = load("res://render/shader_lab.tscn") as PackedScene
	assert_not_null(packed, "shader_lab.tscn loads")
	var inst: Node = packed.instantiate()
	add_child_autofree(inst)

	var lab: ShaderLabController = inst.get_node_or_null("WorldViewport/LabWorld") as ShaderLabController
	assert_not_null(lab, "ShaderLabController resolves inside shader_lab.tscn")

	lab.play_animation_clip(&"charged_heavy", true)
	lab.set_target_mode(ShaderLabController.TargetMode.MODEL_OVERLAY)
	assert_not_null(lab.get_inspected_material(), "Model overlay material active")

	lab.set_target_mode(ShaderLabController.TargetMode.MODEL_REPLACE)
	assert_not_null(lab.get_inspected_material(), "Model replace material active")

	lab.set_target_mode(ShaderLabController.TargetMode.ATTACK_ARC_ONLY)
	assert_not_null(lab.get_inspected_material(), "Attack arc material active")

	lab.set_model_mode(ShaderLabController.ModelMode.GRUNT_DUMMY)
	lab.set_model_mode(ShaderLabController.ModelMode.SHINOBI_MAGE)
	lab.set_target_mode(ShaderLabController.TargetMode.PAIRED_ATTACK)
	assert_not_null(lab.get_inspected_material(), "Paired attack mode active")
