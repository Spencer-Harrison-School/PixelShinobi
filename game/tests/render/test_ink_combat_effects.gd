extends GutTest


func test_lab_defaults_to_ink_print_and_new_stroke_without_replacing_style_splats() -> void:
	var scene: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var lab := scene.get_node("WorldViewport/LabWorld") as ShaderLabController
	assert_true(lab._profile.ink_print_enabled)
	assert_eq(lab._active_shader_path, "res://render/shaders/lab/attack_ink_stroke.gdshader")
	assert_true(lab._attack_slash_enabled)
	var feedback: ImpactFeedback = lab._combat_preview.player._feedback
	feedback.contact(Vector3(0.0, 1.0, 0.0), Vector3.FORWARD, false, Color.RED, null, {ImpactFeedback.FAMILY: &"kick"})
	assert_gt(feedback._bursts.size(), 0)
	var material := feedback._bursts.back().material_override as ShaderMaterial
	var shader: Shader = material.shader
	lab._on_combat_contact({})
	assert_same(material.shader, shader, "Hot reload must preserve the style-specific shader")
	assert_eq(material.get_shader_parameter("style_color"), feedback.profile.vfx_paper_color)
	var toggle := lab.ui_root.find_child("InkBrushworkToggle", true, false) as CheckBox
	toggle.button_pressed = false
	lab._update_fluid_attack_progress()
	assert_false(bool(lab._arc_shader_mat.get_shader_parameter("ink_style_enabled")))
	toggle.button_pressed = true
	lab._update_fluid_attack_progress()
	assert_true(bool(lab._arc_shader_mat.get_shader_parameter("ink_style_enabled")))


func test_ribbon_uses_stable_surface_coordinates_and_shared_palette() -> void:
	var trail := BladeSlashTrail.new()
	trail.feedback_profile = (load("res://render/default_combat_feedback_profile.tres") as CombatFeedbackProfile).duplicate() as CombatFeedbackProfile
	trail.feedback_profile.vfx_ink_color = Color(0.2, 0.3, 0.4)
	add_child_autofree(trail)
	trail.sample(Vector3.ZERO, Vector3.LEFT, 0.0, true)
	trail.sample(Vector3.FORWARD, Vector3.FORWARD + Vector3.LEFT, 0.01, true)
	var distances: Array[float] = trail._distances.duplicate()
	trail.sample(Vector3.FORWARD, Vector3.LEFT, 0.01, false)
	assert_eq(trail._distances, distances, "Age cannot scroll the brush texture along the ribbon")
	var material := trail.material_override as ShaderMaterial
	assert_eq(material.get_shader_parameter("vfx_ink"), trail.feedback_profile.vfx_ink_color)
	assert_eq(trail._distances.size(), trail._tips.size())
	trail.clear()
	assert_eq(trail._distances.size(), 0)
	assert_eq(trail._ages.size(), 0)


func test_world_cover_blocks_contact_vfx_and_removal_restores_them() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	add_child_autofree(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(0, 1, 5)
	camera.make_current()
	var feedback := ImpactFeedback.new()
	feedback.profile = (load("res://render/default_combat_feedback_profile.tres") as CombatFeedbackProfile).duplicate() as CombatFeedbackProfile
	feedback.profile.camera_impulse_enabled = false
	viewport.add_child(feedback)
	var wall := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3, 3, 0.5)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	viewport.add_child(wall)
	await wait_physics_frames(3)
	feedback.contact(Vector3(0, 1, -2), Vector3.FORWARD, false, Color.WHITE)
	assert_eq(feedback._bursts.size(), 0)
	wall.queue_free()
	await wait_physics_frames(3)
	feedback.contact(Vector3(0, 1, -2), Vector3.FORWARD, false, Color.WHITE)
	assert_eq(feedback._bursts.size(), 1)
	var burst: MeshInstance3D = feedback._bursts[0]
	assert_gt(burst.global_position.z, -2.0, "The billboard is offset toward the visible target surface")


func test_elemental_effect_uses_owner_feedback_profile() -> void:
	var player := (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.feedback_profile = (load("res://render/default_combat_feedback_profile.tres") as CombatFeedbackProfile).duplicate() as CombatFeedbackProfile
	player.feedback_profile.vfx_ink_color = Color(0.2, 0.3, 0.4)
	player.enable_player_input = false
	add_child_autofree(player)
	var effect := ChakraFlowVfx.new()
	player.enhancement_rules.add_child(effect)
	assert_same(effect.feedback_profile, player.feedback_profile)
	effect.spawn_payoff_splash(Vector3.ZERO, Color.BLUE)
	var material: ShaderMaterial = effect._splashes[0]["material"]
	assert_eq(material.get_shader_parameter("vfx_ink"), player.feedback_profile.vfx_ink_color)


func test_smoke_shares_owner_palette_and_retains_transformation_coverage_controls() -> void:
	var player := (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.feedback_profile = (load("res://render/default_combat_feedback_profile.tres") as CombatFeedbackProfile).duplicate() as CombatFeedbackProfile
	player.feedback_profile.vfx_paper_color = Color(0.8, 0.7, 0.6)
	player.enable_player_input = false
	add_child_autofree(player)
	var material: ShaderMaterial = player.dash_vfx.smoke_material()
	assert_eq(material.get_shader_parameter("vfx_paper"), player.feedback_profile.vfx_paper_color)
	assert_not_null(material.get_shader_parameter("alpha_curve"))
	player.feedback_profile.ink_vfx_enabled = false
	assert_false(bool(player.dash_vfx.smoke_material().get_shader_parameter("ink_style_enabled")))


func test_empowered_contact_colours_the_core_without_adding_an_extra_effect_layer() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = (load("res://render/default_combat_feedback_profile.tres") as CombatFeedbackProfile).duplicate() as CombatFeedbackProfile
	feedback.profile.camera_impulse_enabled = false
	add_child_autofree(feedback)
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.RED, null, {ImpactFeedback.FAMILY: &"hand", ImpactFeedback.ELEMENTAL: true})
	assert_eq(feedback._bursts.size(), 1)
	var material := feedback._bursts[0].material_override as ShaderMaterial
	assert_eq(material.get_shader_parameter("style_color"), Color.RED)
