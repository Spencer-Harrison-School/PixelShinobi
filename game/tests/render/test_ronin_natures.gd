extends GutTest
## T-053: the Ronin's chakra-nature colour schemes and its shared, glowing markings material.

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const NATURES: Array[String] = ["fire", "water", "lightning"]


func test_every_nature_recolours_the_ronin_and_lights_its_markings() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var renderer: ShinobiNatureRenderer = player.animator.nature_renderer
	assert_not_null(renderer, "Player has a nature renderer")
	assert_true(renderer.get_bound_slot_names().has("markings"), "The model exports a shared markings slot")
	for id: String in NATURES:
		var nature: Nature = load("res://data/natures/%s.tres" % id) as Nature
		player.animator.apply_nature(nature)
		var coat: StylizedMaterial = renderer.get_slot_material("outer_robe")
		assert_eq(coat.base_color, nature.slot_color("outer_robe"), "%s colours the coat from its palette" % id)
		var marks: StylizedMaterial = renderer.get_slot_material("markings")
		assert_gt(marks.emission_intensity, 0.0, "%s markings glow" % id)
		assert_eq(marks.emission_color, nature.slot_color("markings"), "%s markings glow in its own colour" % id)
		var skin: StylizedMaterial = renderer.get_slot_material("skin")
		assert_eq(skin.emission_intensity, 0.0, "Skin never glows")


func test_markings_follow_the_glow_setting_and_fall_back_to_the_effect_colour() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var renderer: ShinobiNatureRenderer = player.animator.nature_renderer
	var nature: Nature = (load("res://data/natures/fire.tres") as Nature).duplicate() as Nature
	nature.slot_colors.erase("markings")
	player.animator.apply_nature(nature)
	assert_eq(renderer.get_slot_material("markings").emission_color, nature.effect_color,
		"A nature without a markings colour glows in its jutsu colour")
	renderer.markings_glow_intensity = 4.0
	assert_almost_eq(renderer.get_slot_material("markings").emission_intensity, 4.0, 0.001, "Glow strength is tunable")
