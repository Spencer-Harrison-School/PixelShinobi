extends GutTest

const PROFILE = preload("res://render/default_combat_feedback_profile.tres")


func test_heavy_impact_eases_in_and_out_and_expires() -> void:
	var channel := TimeScaleChannel.new()
	PROFILE.request_impact(channel, CombatFeedbackProfile.Impact.HEAVY)
	var lead: float = channel.advance(0.02)
	var bottom: float = channel.advance(0.045)
	var tail: float = channel.advance(0.05)
	assert_lt(lead, 1.0)
	assert_lt(bottom, lead)
	assert_gt(tail, bottom)
	assert_lt(tail, 1.0)
	assert_eq(channel.advance(0.016), 1.0)


func test_overlapping_requests_use_slowest_rate_and_age_at_normal_speed() -> void:
	var channel := TimeScaleChannel.new()
	channel.set_rate(&"weave", 0.4)
	var freeze := Curve.new()
	freeze.add_point(Vector2(0.0, 0.0))
	freeze.add_point(Vector2(1.0, 0.0))
	channel.play(&"impact", 0.08, freeze)
	assert_eq(channel.advance(0.04), 0.0)
	assert_almost_eq(channel.advance(0.08), 0.2, 0.0001, "Half the step is stopped and half runs at weave speed")
	assert_eq(channel.advance(0.01), 0.4)
	channel.clear(&"weave")
	assert_eq(channel.advance(0.01), 1.0)
