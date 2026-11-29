extends GutTest


func test_starts_at_calm_floor_and_only_foundation_stem_is_audible() -> void:
	var model := MusicIntensity.new()
	assert_almost_eq(model.intensity, model.calm_floor, 0.0001)
	assert_eq(model.stem_linear_gain(0, 0.0, 0.05), 1.0)
	assert_eq(model.stem_linear_gain(1, 0.22, 0.38), 0.0)
	assert_eq(model.stem_linear_gain(4, 0.86, 0.98), 0.0)


func test_encounter_waves_and_hits_escalate_intensity_and_decay_smoothly() -> void:
	var model := MusicIntensity.new()
	model.set_encounter(true, 0, 5)
	model.advance(1.0)
	assert_gt(model.intensity, 0.35)
	assert_gt(model.stem_linear_gain(1, 0.22, 0.38), 0.7)

	# Chaining hits + infusion + later wave should push into top climax stems.
	model.set_encounter(true, 2, 10)
	model.set_infusion_active(true)
	model.on_hit(false)
	model.on_hit(true)
	model.on_cast()
	model.advance(1.0)
	assert_gt(model.intensity, 0.9)
	assert_gt(model.stem_linear_gain(3, 0.68, 0.84), 0.95)
	assert_gt(model.stem_linear_gain(4, 0.86, 0.98), 0.25)

	# Room clear exhales back toward calm floor slower than combat rise.
	model.set_infusion_active(false)
	model.on_room_cleared()
	var after_short: float = model.advance(0.25)
	assert_gt(after_short, model.calm_floor)
	var after_long: float = model.advance(5.0)
	assert_almost_eq(after_long, model.calm_floor, 0.001)


func test_low_health_adds_urgency_only_during_active_combat() -> void:
	var model := MusicIntensity.new()
	model.set_health_ratio(0.15)
	model.advance(1.0)
	assert_almost_eq(model.intensity, model.calm_floor, 0.001)

	model.set_encounter(true, 0, 4)
	var low_hp_target: float = model.target_intensity
	model.set_health_ratio(1.0)
	assert_gt(low_hp_target, model.target_intensity)


func test_twin_weave_ducks_mid_stems_while_preserving_foundation_and_breath() -> void:
	var model := MusicIntensity.new()
	model.intensity = 1.0
	model.set_twin_weaving(true)
	assert_almost_eq(model.stem_linear_gain(0, 0.0, 0.05), 1.0, 0.0001)
	assert_almost_eq(model.stem_linear_gain(1, 0.22, 0.38), model.twin_weave_mid_stem_duck, 0.0001)
	assert_almost_eq(model.stem_linear_gain(2, 0.44, 0.62), model.twin_weave_mid_stem_duck, 0.0001)
	assert_almost_eq(model.stem_linear_gain(3, 0.68, 0.84), model.twin_weave_mid_stem_duck, 0.0001)
	assert_almost_eq(model.stem_linear_gain(4, 0.86, 0.98), 1.0, 0.0001)


func test_death_silences_all_stems_and_invalid_delta_is_ignored() -> void:
	var model := MusicIntensity.new()
	model.set_encounter(true, 1, 6)
	model.advance(1.0)
	var snapshot: float = model.intensity
	assert_almost_eq(model.advance(-1.0), snapshot, 0.0001)
	assert_almost_eq(model.advance(NAN), snapshot, 0.0001)

	model.set_dead(true)
	assert_eq(model.stem_linear_gain(0, 0.0, 0.05), 0.0)
	assert_eq(model.stem_linear_gain(4, 0.86, 0.98), 0.0)
