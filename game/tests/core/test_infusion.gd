extends GutTest

func test_activation_refresh_expiry_and_invalid_delta() -> void:
	var state := InfusionState.new()
	var config := InfusionDef.new()
	var nature: Nature = preload("res://data/natures/ember.tres")
	assert_true(state.activate(nature, config))
	state.advance(3.0)
	assert_eq(state.remaining, 5.0)
	assert_true(state.activate(nature, config))
	assert_eq(state.remaining, 8.0)
	state.advance(NAN)
	state.advance(-1.0)
	assert_eq(state.remaining, 8.0)
	state.advance(9.0)
	assert_false(state.is_active())
	assert_null(state.nature)
	assert_null(state.definition)

func test_invalid_definition_never_replaces_active_effect() -> void:
	var state := InfusionState.new()
	var config := InfusionDef.new()
	var nature: Nature = preload("res://data/natures/ember.tres")
	state.activate(nature, config)
	var invalid := InfusionDef.new()
	invalid.duration = NAN
	assert_false(state.activate(nature, invalid))
	assert_false(state.activate(null, config))
	assert_eq(state.remaining, 8.0)
	state.clear()
	assert_false(state.is_active())

func test_all_natures_scale_effects_without_multiplying_base_strike_damage() -> void:
	for name: String in ["ember", "tide", "spark"]:
		var nature: Nature = load("res://data/natures/%s.tres" % name) as Nature
		var profile: VerbProfile = NatureVerbs.for_infusion(nature, 0.25)
		var hit: Dictionary = NatureVerbs.make_hit(profile, 7.0, Vector3.RIGHT)
		assert_eq(Hit.damage_of(hit), 7.0)
		assert_eq(profile.element, nature.element)
		assert_almost_eq(profile.knockback, nature.knockback * 0.25, 0.00001)
		assert_almost_eq(profile.burn_dps, nature.burn_dps * 0.25, 0.00001)
		assert_almost_eq(profile.slow_amount, nature.slow_amount * 0.25, 0.00001)

func test_infusion_recipe_is_unique_and_uses_normal_jutsu_data() -> void:
	var jutsu: JutsuDef = preload("res://data/jutsu/infusion.tres")
	assert_eq(jutsu.chakra_cost, 20.0)
	assert_eq(jutsu.infusion.duration, 8.0)
	assert_eq(jutsu.infusion.effect_strength, 0.25)
	assert_ne(JutsuMatcher.recipe_key(jutsu), JutsuMatcher.recipe_key(preload("res://data/jutsu/bullet.tres")))
	assert_ne(JutsuMatcher.recipe_key(jutsu), JutsuMatcher.recipe_key(preload("res://data/jutsu/wall.tres")))
