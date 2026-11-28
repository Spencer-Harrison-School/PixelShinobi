extends GutTest
func test_bounded_bursts_private_materials_and_cleanup() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	feedback.profile.max_bursts = 2
	add_child_autofree(feedback)
	var scale_before: float = Engine.time_scale
	for i: int in 5:
		feedback.contact(Vector3.ZERO, Vector3.FORWARD, true, Color.RED)
	assert_eq(feedback._bursts.size(), 2)
	assert_ne(feedback._bursts[0].material_override, feedback._bursts[1].material_override)
	feedback._process(1.0)
	assert_true(feedback._bursts.is_empty())
	assert_eq(Engine.time_scale, scale_before)
	feedback.contact(Vector3.ZERO, Vector3.FORWARD, false, Color.BLUE)
	feedback.reset()
	assert_true(feedback._bursts.is_empty())

func test_disabled_feedback_does_not_allocate() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.enabled = false
	add_child_autofree(feedback)
	feedback.contact(Vector3.ZERO, Vector3.FORWARD, false, Color.WHITE)
	assert_true(feedback._bursts.is_empty())

func test_contact_stays_in_world_space_when_attacker_moves() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	add_child_autofree(feedback)
	var point := Vector3(1, 2, 3)
	feedback.contact(point, Vector3.RIGHT, false, Color.RED)
	feedback.position += Vector3(5, 0, 0)
	assert_eq(feedback._bursts[0].global_position, point)

func test_shake_only_on_contact_and_settles_back_to_baseline() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	add_child_autofree(feedback)
	feedback._process(0.016)
	assert_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO, "No shake without a contact")
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, true, Color.RED)
	feedback._process(0.001)
	assert_ne(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO)
	feedback._process(1.0)
	assert_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO)

func test_ink_splat_gets_its_own_seed_and_hit_direction() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	add_child_autofree(feedback)
	feedback.contact(Vector3.ZERO, Vector3.RIGHT * 3.0, false, Color.RED)
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.RED)
	var a := feedback._bursts[0].material_override as ShaderMaterial
	var b := feedback._bursts[1].material_override as ShaderMaterial
	assert_ne(a.get_shader_parameter("seed"), b.get_shader_parameter("seed"))
	assert_true((a.get_shader_parameter("hit_direction") as Vector3).is_equal_approx(Vector3.RIGHT))
