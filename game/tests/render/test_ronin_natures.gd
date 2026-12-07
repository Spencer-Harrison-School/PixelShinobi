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

## T-126: a rendering style's costume pigments mute a nature's palette; they must not flatten every
## nature to the same colours (they did under the ink-print and soft-cel profiles).
func test_style_profile_pigments_do_not_hide_the_nature_palette() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var renderer: ShinobiNatureRenderer = player.animator.nature_renderer
	var profile := (load("res://render/ink_print_visual_style_profile.tres") as VisualStyleProfile).duplicate() as VisualStyleProfile
	assert_true(profile.costume_colors.has("outer_robe"), "The ink-print profile sets a coat pigment")
	assert_gt(profile.costume_nature_strength, 0.5, "Natures show through it")
	renderer.style_profile = profile
	var pigment: Color = profile.costume_colors["outer_robe"]
	var coats: Array[Color] = []
	for id: String in ["fire", "water", "lightning", "gale", "stone"]:
		var nature: Nature = load("res://data/natures/%s.tres" % id) as Nature
		player.animator.apply_nature(nature)
		var coat: Color = renderer.get_slot_material("outer_robe").base_color
		var expected: Color = pigment.lerp(nature.slot_color("outer_robe") as Color, profile.costume_nature_strength)
		assert_true(coat.is_equal_approx(expected), "%s coat is its palette seen through the pigment" % id)
		assert_false(coats.has(coat), "%s coat differs from the other natures" % id)
		coats.append(coat)
	player.animator.apply_nature(load("res://data/natures/baseline.tres") as Nature)
	assert_false(coats.has(renderer.get_slot_material("outer_robe").base_color), "The plain look is none of the nature coats")
	profile.costume_nature_strength = 0.0
	player.animator.apply_nature(load("res://data/natures/fire.tres") as Nature)
	assert_true(renderer.get_slot_material("outer_robe").base_color.is_equal_approx(pigment), "Strength 0 is the old behaviour")
