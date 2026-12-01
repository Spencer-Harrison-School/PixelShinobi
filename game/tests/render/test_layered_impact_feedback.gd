extends GutTest
## T-064: layered impact feedback driven by the hit's reaction class.

class FlashTarget extends Node3D:
	var flashes: Array[float] = []
	func set_hit_flash(amount: float) -> void:
		flashes.append(amount)

const CLASS_ORDER: Array[int] = [
	Hit.Reaction.STUN, Hit.Reaction.STAGGER, Hit.Reaction.POP_UP, Hit.Reaction.KNOCKDOWN, Hit.Reaction.FLYBACK,
]

var _camera: Camera3D


func _profile() -> CombatFeedbackProfile:
	return (preload("res://render/default_combat_feedback_profile.tres") as CombatFeedbackProfile).duplicate() as CombatFeedbackProfile


func _feedback(profile: CombatFeedbackProfile = null) -> ImpactFeedback:
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.make_current()
	var feedback := ImpactFeedback.new()
	feedback.profile = profile if profile != null else _profile()
	add_child_autofree(feedback)
	return feedback


func _strike(feedback: ImpactFeedback, reaction: int, detail: Dictionary = {}) -> void:
	detail[ImpactFeedback.REACTION] = reaction
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.WHITE, null, detail)


func test_shake_and_rumble_rise_with_reaction_class_and_rumble_is_on_by_default() -> void:
	var profile := _profile()
	assert_true(profile.rumble_enabled, "Rumble on by default")
	var feedback := _feedback(profile)
	var shakes: Array[float] = []
	var rumbles: Array[float] = []
	for reaction: int in CLASS_ORDER:
		_strike(feedback, reaction)
		shakes.append(feedback.last_shake_pixels)
		rumbles.append(feedback.last_rumble)
	for i: int in range(1, CLASS_ORDER.size()):
		assert_gte(shakes[i], shakes[i - 1], "Shake never drops as the class gets heavier")
		assert_gt(rumbles[i], rumbles[i - 1], "Rumble rises with the class")
	assert_gt(shakes[shakes.size() - 1], shakes[0], "Flyback shakes harder than stun")
	for rumble: float in rumbles:
		assert_gt(rumble, 0.0, "Rumble plays whenever shake does")


func test_shake_setting_scales_shake_and_zero_silences_shake_and_rumble() -> void:
	var profile := _profile()
	var feedback := _feedback(profile)
	_strike(feedback, Hit.Reaction.KNOCKDOWN)
	var full: float = feedback.last_shake_pixels
	profile.shake_scale = 0.5
	_strike(feedback, Hit.Reaction.KNOCKDOWN)
	assert_almost_eq(feedback.last_shake_pixels, full * 0.5, 0.001)
	profile.shake_scale = 0.0
	feedback.last_rumble = 0.0
	_strike(feedback, Hit.Reaction.KNOCKDOWN)
	assert_eq(feedback.last_shake_pixels, 0.0)
	assert_eq(feedback.last_rumble, 0.0, "No rumble without shake")


func test_rumble_setting_scales_rumble() -> void:
	var profile := _profile()
	var full: float = profile.rumble_for(Hit.Reaction.STAGGER, false)
	profile.rumble_scale = 0.5
	assert_almost_eq(profile.rumble_for(Hit.Reaction.STAGGER, false), full * 0.5, 0.001)


func test_player_getting_hit_shakes_much_less_than_landing_any_hit() -> void:
	var profile := _profile()
	var feedback := _feedback(profile)
	feedback.received(Hit.make(10.0, Vector3.LEFT * 3.0))
	var received_energy: float = feedback.last_shake_pixels * profile.camera_impulse_duration * profile.received_shake_duration_scale
	var received_rumble: float = feedback.last_rumble
	assert_gt(received_energy, 0.0, "The player still feels the hit")
	_strike(feedback, Hit.Reaction.STUN)
	var lightest_energy: float = feedback.last_shake_pixels * profile.camera_impulse_duration
	assert_lt(received_energy, lightest_energy * 0.5, "Weaker than even the lightest hit landed")
	assert_lt(received_rumble, feedback.last_rumble)


func test_hit_flash_scales_by_class_and_clears_after_a_frame_or_two() -> void:
	var profile := _profile()
	var feedback := _feedback(profile)
	var target := FlashTarget.new()
	add_child_autofree(target)
	_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.TARGET: target})
	var stun_amount: float = target.flashes[0]
	assert_gt(stun_amount, 0.0)
	assert_true(feedback.is_flashing(target))
	assert_lte(profile.flash_time_for(Hit.Reaction.FLYBACK, false), 0.051, "At most about two frames at 60 fps")
	feedback._process(0.06)
	assert_false(feedback.is_flashing(target))
	assert_eq(target.flashes[target.flashes.size() - 1], 0.0, "Flash cleared")
	_strike(feedback, Hit.Reaction.FLYBACK, {ImpactFeedback.TARGET: target})
	assert_gt(target.flashes[target.flashes.size() - 1], stun_amount, "Heavier class flashes brighter")
	profile.flash_scale = 0.0
	feedback.reset()
	var count: int = target.flashes.size()
	_strike(feedback, Hit.Reaction.FLYBACK, {ImpactFeedback.TARGET: target})
	assert_eq(target.flashes.size(), count, "Flash setting at 0 turns the flash off")


func test_grunt_flash_hook_whitens_and_restores_its_material() -> void:
	var grunt := preload("res://actors/enemies/grunt.tscn").instantiate() as Grunt
	grunt.definition = (preload("res://data/enemies/grunt.tres") as EnemyDef).duplicate() as EnemyDef
	grunt.ai_enabled = false
	add_child_autofree(grunt)
	await get_tree().process_frame
	var base: Color = grunt._material.base_color
	grunt.set_hit_flash(1.0)
	assert_eq(grunt._material.base_color, Color.WHITE)
	assert_gt(grunt._material.emission_intensity, 0.0)
	grunt.set_hit_flash(0.0)
	assert_eq(grunt._material.base_color, base)


func _vfx_modes(feedback: ImpactFeedback) -> Array[Vector2i]:
	var modes: Array[Vector2i] = []
	for burst: MeshInstance3D in feedback._bursts:
		var material := burst.material_override as ShaderMaterial
		if material.shader == ImpactFeedback.STYLE_SHADER:
			modes.append(Vector2i(int(material.get_shader_parameter("style_mode")), int(material.get_shader_parameter("nature_mode"))))
		else:
			modes.append(Vector2i(-99, 0))
	return modes


func test_impact_vfx_match_style_and_nature() -> void:
	var feedback := _feedback()
	_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.FAMILY: &"hand"})
	assert_eq(_vfx_modes(feedback), [Vector2i(CombatFeedbackProfile.STYLE_VFX_PULSE, 0)] as Array[Vector2i], "Gentle Palm: chakra pulse only")
	feedback.reset()
	_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.FAMILY: &"kick"})
	assert_eq(_vfx_modes(feedback), [Vector2i(CombatFeedbackProfile.STYLE_VFX_ARC, 0)] as Array[Vector2i], "Wind Step: wind arc only")
	feedback.reset()
	for nature_path: String in ["res://data/natures/fire.tres", "res://data/natures/lightning.tres", "res://data/natures/water.tres"]:
		var nature := load(nature_path) as Nature
		_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.FAMILY: &"kick", ImpactFeedback.INFUSION: nature})
		assert_eq(_vfx_modes(feedback), [Vector2i(CombatFeedbackProfile.STYLE_VFX_ARC, int(nature.element))] as Array[Vector2i], nature_path)
		feedback.reset()
	_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.FAMILY: &"blade"})
	assert_eq(_vfx_modes(feedback), [Vector2i(-99, 0)] as Array[Vector2i], "Unmapped families keep the ink splat")


func test_style_vfx_toggle_restores_ink_splat() -> void:
	var profile := _profile()
	profile.style_vfx_enabled = false
	var feedback := _feedback(profile)
	_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.FAMILY: &"hand", ImpactFeedback.INFUSION: load("res://data/natures/fire.tres")})
	assert_eq(_vfx_modes(feedback), [Vector2i(-99, 0)] as Array[Vector2i])


func test_style_vfx_stay_smaller_than_the_ink_splat() -> void:
	var profile := _profile()
	assert_lt(profile.style_vfx_size, profile.light_size, "Supports the pose, never hides it")
	assert_lt(profile.style_vfx_heavy_size, profile.heavy_size)


func test_every_selectable_move_has_a_style_vfx() -> void:
	var profile := _profile()
	for style_path: String in ShaderLabController.STYLE_PATHS:
		var style := load(style_path) as TaijutsuStyle
		for move: TaijutsuMove in style.moves:
			assert_true(profile.family_vfx.has(move.contact_family), "%s family %s" % [move.id, move.contact_family])


func test_damage_numbers_off_by_default_and_snap_when_on() -> void:
	var profile := _profile()
	assert_false(profile.damage_numbers_enabled, "The human decides whether to ship them")
	var feedback := _feedback(profile)
	_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.DAMAGE: 6.0})
	assert_null(feedback._numbers)
	profile.damage_numbers_enabled = true
	_strike(feedback, Hit.Reaction.STUN, {ImpactFeedback.DAMAGE: 6.0})
	assert_not_null(feedback._numbers)
	assert_eq(feedback._numbers.count(), 1)
	var label := feedback._numbers.get_child(0) as Label3D
	assert_eq(label.text, "6")
	assert_eq(label.texture_filter, BaseMaterial3D.TEXTURE_FILTER_NEAREST)
	feedback._numbers._process(feedback._numbers.lifetime + 0.01)
	assert_eq(feedback._numbers.count(), 0)


func _requested_hold(profile: CombatFeedbackProfile, strength: CombatFeedbackProfile.Impact) -> float:
	var channel := TimeScaleChannel.new()
	profile.request_impact(channel, strength)
	var id: StringName = CombatFeedbackProfile.IMPACT_IDS[strength]
	return channel._requests[id].duration if channel.has_request(id) else 0.0


func test_hit_stop_setting_scales_hold() -> void:
	var profile := _profile()
	assert_almost_eq(_requested_hold(profile, CombatFeedbackProfile.Impact.HEAVY), profile.heavy_hold, 0.0001)
	profile.hit_stop_scale = 0.5
	assert_almost_eq(_requested_hold(profile, CombatFeedbackProfile.Impact.LIGHT), profile.light_hold * 0.5, 0.0001)
	assert_almost_eq(_requested_hold(profile, CombatFeedbackProfile.Impact.FINISHER), profile.finisher_hold * 0.5, 0.0001)
	profile.hit_stop_scale = 0.0
	assert_eq(_requested_hold(profile, CombatFeedbackProfile.Impact.HEAVY), 0.0, "Slider at 0 skips the hold")


func test_settings_panel_sliders_write_strengths() -> void:
	var panel := VisualSettingsPanel.new()
	add_child_autofree(panel)
	var profile := _profile()
	panel.bind_feedback_profile(profile)
	assert_eq(panel.get_feel_slider_keys(), PackedStringArray(["shake_scale", "rumble_scale", "flash_scale", "hit_stop_scale"]))
	for key: String in panel.get_feel_slider_keys():
		var slider := panel._sliders[key] as HSlider
		assert_almost_eq(slider.value, 1.0, 0.001, "%s starts at the authored feel" % key)
		slider.value = 0.35
		assert_almost_eq(float(profile.get(key)), 0.35, 0.001, "%s slider writes the profile" % key)
	panel.set_feel_strength("shake_scale", 5.0)
	assert_almost_eq(profile.shake_scale, VisualSettingsPanel.SLIDER_MAX, 0.001)
	(panel._feel_checkboxes["damage_numbers_enabled"] as CheckBox).button_pressed = true
	assert_true(profile.damage_numbers_enabled)
