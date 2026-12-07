extends GutTest
## T-126: one nature material behind every effect shape, styled per nature from data.

const LIBRARY: NatureVfxLibrary = preload("res://data/vfx/library.tres")
const NATURE_IDS: Array[String] = ["fire", "water", "lightning", "gale", "stone"]
## Uniforms every shape shader must share: the nature material and the ink brushwork.
const SHARED_UNIFORMS: Array[String] = [
	"band_deep", "band_mid", "band_light", "band_foam", "band_bias", "band_breakup",
	"contour_width", "emission_boost", "noise_kind", "noise_scale", "noise_scroll", "noise_warp",
	"seed", "ink_style_enabled", "vfx_ink", "vfx_paper", "brush_breakup",
]


func _nature(id: String) -> Nature:
	return load("res://data/natures/%s.tres" % id) as Nature


func _uniforms(shader: Shader) -> Array[String]:
	var names: Array[String] = []
	for entry: Dictionary in shader.get_shader_uniform_list():
		names.append(String(entry["name"]))
	return names


func _profile() -> CombatFeedbackProfile:
	return (preload("res://render/default_combat_feedback_profile.tres") as CombatFeedbackProfile).duplicate() as CombatFeedbackProfile


func _feedback(profile: CombatFeedbackProfile) -> ImpactFeedback:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var feedback := ImpactFeedback.new()
	feedback.profile = profile
	add_child_autofree(feedback)
	return feedback


func test_every_playable_nature_has_its_own_style_and_others_fall_back() -> void:
	assert_not_null(LIBRARY.fallback, "Neutral chakra style")
	for id: String in NATURE_IDS:
		var style: NatureVfxStyle = LIBRARY.style_for(_nature(id))
		assert_eq(String(style.nature_id), id)
		assert_true(LIBRARY.has_style(_nature(id)), id)
	var unknown := Nature.new()
	unknown.id = &"not_a_nature"
	assert_eq(LIBRARY.style_for(unknown), LIBRARY.fallback, "A nature without a style uses the chakra style")
	assert_eq(LIBRARY.style_for(null), LIBRARY.fallback)
	assert_eq(LIBRARY.all_styles().size(), NATURE_IDS.size() + 1)


func test_all_four_shape_shaders_share_the_nature_material() -> void:
	for shader: Shader in [NatureVfx.SURFACE_SHADER, NatureVfx.SMEAR_SHADER, NatureVfx.BURST_SHADER, NatureVfx.PARTICLE_SHADER]:
		var names: Array[String] = _uniforms(shader)
		assert_gt(names.size(), 0, shader.resource_path + " compiles")
		for uniform_name: String in SHARED_UNIFORMS:
			assert_has(names, uniform_name, shader.resource_path)


func test_one_style_restyles_every_shape() -> void:
	var profile := _profile()
	for style: NatureVfxStyle in LIBRARY.all_styles():
		var materials: Array[ShaderMaterial] = [
			NatureVfx.surface_material(style, profile, 4.0),
			NatureVfx.smear_material(style, profile, 4.0),
			NatureVfx.burst_material(style, false, profile, 4.0),
		]
		for layer: NatureVfxParticleLayer in style.particle_layers:
			materials.append(NatureVfx.particle_material(style, layer, profile, 4.0))
		assert_gt(style.particle_layers.size(), 1, style.display_name + " layers its particles")
		for material: ShaderMaterial in materials:
			assert_eq(material.get_shader_parameter("band_deep"), style.band_deep)
			assert_eq(material.get_shader_parameter("band_foam"), style.band_foam)
			assert_eq(material.get_shader_parameter("noise_kind"), int(style.noise_kind))
			assert_eq(material.get_shader_parameter("vfx_ink"), profile.vfx_ink_color, "Shares the T-123 ink")
			assert_eq(material.get_shader_parameter("seed"), 4.0)


func test_nature_styles_read_differently() -> void:
	var kinds: Array[int] = []
	var shapes: Array[int] = []
	for id: String in NATURE_IDS:
		var style: NatureVfxStyle = LIBRARY.style_for(_nature(id))
		kinds.append(int(style.noise_kind))
		shapes.append(int(style.particle_layers[0].shape))
	assert_eq(kinds, [NatureVfxStyle.NoiseKind.TONGUES, NatureVfxStyle.NoiseKind.FLOW, NatureVfxStyle.NoiseKind.VEINS, NatureVfxStyle.NoiseKind.FLOW, NatureVfxStyle.NoiseKind.CHUNKS] as Array[int])
	assert_eq(shapes, [NatureVfxStyle.ParticleShape.EMBER, NatureVfxStyle.ParticleShape.DROPLET, NatureVfxStyle.ParticleShape.SHARD, NatureVfxStyle.ParticleShape.EMBER, NatureVfxStyle.ParticleShape.CHUNK] as Array[int])
	var earth: NatureVfxStyle = LIBRARY.style_for(_nature("stone"))
	assert_eq(earth.burst_streaks, 0, "Earth has no bolts: it must not read as lightning")
	assert_eq(int(earth.particle_layers[1].shape), NatureVfxStyle.ParticleShape.PUFF, "Earth throws dust")
	assert_gt(LIBRARY.style_for(_nature("water")).burst_blob, 0.5, "Water is drops that merge")
	assert_gt(absf(LIBRARY.style_for(_nature("gale")).burst_swirl), 0.5, "Wind is curved flow lines")


func test_enhanced_hit_uses_the_natures_burst_and_particles() -> void:
	var feedback := _feedback(_profile())
	for id: String in NATURE_IDS:
		var nature: Nature = _nature(id)
		feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, nature.effect_color, null,
			{ImpactFeedback.FAMILY: &"hand", ImpactFeedback.ELEMENTAL: true, ImpactFeedback.NATURE: nature})
		assert_eq(feedback._bursts.size(), 1, "One layer: the nature burst replaces the style pulse")
		var material := feedback._bursts[0].material_override as ShaderMaterial
		assert_eq(material.shader, NatureVfx.BURST_SHADER, id)
		assert_eq(material.get_shader_parameter("band_mid"), LIBRARY.style_for(nature).band_mid, id)
		assert_eq(material.get_shader_parameter("hit_direction"), Vector3.RIGHT)
		var style: NatureVfxStyle = LIBRARY.style_for(nature)
		assert_eq(feedback._particles.size(), style.particle_layers.size(), id + ": one emitter per layer")
		var thrown: int = 0
		for emitter: GPUParticles3D in feedback._particles:
			thrown += emitter.amount
		assert_eq(thrown, style.particle_count_for(false), id)
		var wave := feedback._bursts[0].get_node_or_null("Shockwave") as MeshInstance3D
		assert_not_null(wave, id + " shockwave")
		assert_lt((wave.material_override as ShaderMaterial).render_priority, material.render_priority, "The wave draws under the burst")
		assert_not_null(feedback._bursts[0].get_node_or_null("FlashLight"), id + " light flash")
		feedback.reset()
		assert_eq(feedback._particles.size(), 0)


func test_heavy_nature_hit_is_bigger_and_throws_more() -> void:
	var feedback := _feedback(_profile())
	var nature: Nature = _nature("water")
	var style: NatureVfxStyle = LIBRARY.style_for(nature)
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, true, nature.effect_color, null,
		{ImpactFeedback.ELEMENTAL: true, ImpactFeedback.NATURE: nature})
	assert_almost_eq((feedback._bursts[0].mesh as QuadMesh).size.x, style.burst_size * style.burst_heavy_scale * 2.0, 0.001)
	var thrown: int = 0
	for emitter: GPUParticles3D in feedback._particles:
		thrown += emitter.amount
	assert_eq(thrown, style.particle_count_for(true))
	assert_gt(style.particle_count_for(true), style.particle_count_for(false))


func test_plain_hits_and_the_toggle_keep_the_older_effects() -> void:
	var profile := _profile()
	var feedback := _feedback(profile)
	var nature: Nature = _nature("fire")
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.WHITE, null,
		{ImpactFeedback.FAMILY: &"hand", ImpactFeedback.NATURE: nature})
	assert_eq((feedback._bursts[0].material_override as ShaderMaterial).shader, ImpactFeedback.STYLE_SHADER, "No enhancement: style pulse")
	assert_eq(feedback._particles.size(), 0)
	feedback.reset()
	profile.nature_hit_vfx_enabled = false
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.WHITE, null,
		{ImpactFeedback.FAMILY: &"hand", ImpactFeedback.ELEMENTAL: true, ImpactFeedback.NATURE: nature})
	assert_eq((feedback._bursts[0].material_override as ShaderMaterial).shader, ImpactFeedback.STYLE_SHADER, "Toggle off")
	feedback.reset()
	profile.nature_hit_vfx_enabled = true
	profile.nature_hit_particles_enabled = false
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.WHITE, null,
		{ImpactFeedback.ELEMENTAL: true, ImpactFeedback.NATURE: nature})
	assert_eq((feedback._bursts[0].material_override as ShaderMaterial).shader, NatureVfx.BURST_SHADER)
	assert_eq(feedback._particles.size(), 0, "Particles off: the burst's own flecks remain")
	feedback.reset()
	profile.nature_hit_shockwave_enabled = false
	profile.nature_hit_light_enabled = false
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.WHITE, null,
		{ImpactFeedback.ELEMENTAL: true, ImpactFeedback.NATURE: nature})
	assert_null(feedback._bursts[0].get_node_or_null("Shockwave"), "Shockwave off")
	assert_null(feedback._bursts[0].get_node_or_null("FlashLight"), "Light off")


func test_ribbon_mesh_maps_the_stroke_along_u() -> void:
	var mesh: ArrayMesh = NatureVfx.ribbon_mesh(1.0, 0.4, PI, 8)
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	assert_eq(vertices.size(), 18)
	assert_eq(uvs[0], Vector2(0.0, 0.0))
	assert_eq(uvs[uvs.size() - 1], Vector2(1.0, 1.0))
	assert_almost_eq(vertices[0].length(), 0.8, 0.001, "Inner edge")
	assert_almost_eq(vertices[1].length(), 1.2, 0.001, "Outer edge")


func test_lab_gallery_shows_every_style_in_every_shape() -> void:
	var gallery := ShaderLabVfxLibrary.new()
	add_child_autofree(gallery)
	gallery.particles_enabled = false
	gallery.setup(_profile())
	assert_eq(gallery._columns.size(), LIBRARY.all_styles().size())
	gallery.seek(0.3)
	for column: Dictionary in gallery._columns:
		assert_almost_eq(float((column["burst"] as ShaderMaterial).get_shader_parameter("progress")), 0.5, 0.01)
		assert_almost_eq(float((column["smear"] as ShaderMaterial).get_shader_parameter("progress")), 0.5, 0.01)
		for part: String in ["Orb", "Smear", "Hit"]:
			assert_not_null((column["root"] as Node3D).get_node_or_null(part), part)

## The model's nature palette and the nature's hit effect are switched by the same thing (the
## enhancement word), for all five natures.
func test_model_colours_and_hit_effects_follow_the_active_nature_together() -> void:
	var player: PlayerController = (preload("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_physics_process(false)
	player.transformation.set_process(false)
	for id: String in NATURE_IDS:
		var nature: Nature = _nature(id)
		player.set_nature(nature)
		assert_eq(player.nature_renderer.nature.id, &"baseline", id + ": plain look before the word")
		assert_false(player.strikes_carry_nature(), id + ": plain hits before the word")
		var word: ChakraWordDef = null
		for candidate: ChakraWordDef in player.available_chakra_words():
			if candidate.is_enhancement():
				word = candidate
		assert_not_null(word, id + " has an enhancement word")
		assert_true(player.chakra_word.activate(word, nature), id)
		player.transformation.advance(0.1)
		assert_same(player.nature_renderer.nature, nature, id + ": the model wears the nature")
		assert_eq(player.nature_renderer.get_slot_material("outer_robe").base_color, nature.slot_color("outer_robe"), id + " coat colour")
		assert_true(player.strikes_carry_nature(), id + ": hits carry the nature while the model wears it")
		player._feedback.reset()
		player._feedback.contact(player.global_position + Vector3(0.0, 1.0, -1.0), Vector3.FORWARD, false, nature.effect_color, null,
			{ImpactFeedback.ELEMENTAL: player.strikes_carry_nature(), ImpactFeedback.NATURE: player.nature})
		var burst := player._feedback._bursts.back().material_override as ShaderMaterial
		assert_eq(burst.shader, NatureVfx.BURST_SHADER, id)
		assert_eq(burst.get_shader_parameter("band_mid"), LIBRARY.style_for(nature).band_mid, id + ": its own effect, not the fallback")
		player.chakra_word.advance(31.0)
		player.transformation.advance(0.1)
		assert_eq(player.nature_renderer.nature.id, &"baseline", id + ": back to plain when the word ends")
		assert_false(player.strikes_carry_nature(), id)
