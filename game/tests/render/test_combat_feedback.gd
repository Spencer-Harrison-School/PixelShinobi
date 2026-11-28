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
