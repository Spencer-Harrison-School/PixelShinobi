extends GutTest

const HUD_SCENE: PackedScene = preload("res://ui/combat_hud.tscn")

var hud: CombatHUD
var wall: JutsuDef
var infusion: JutsuDef
var ember: Nature
var ember_word: ChakraWordDef


func before_each() -> void:
	hud = HUD_SCENE.instantiate() as CombatHUD
	add_child_autofree(hud)
	wall = load("res://data/jutsu/wall.tres") as JutsuDef
	infusion = load("res://data/jutsu/infusion.tres") as JutsuDef
	ember = load("res://data/natures/ember.tres") as Nature
	ember_word = load("res://data/chakra_words/ember_detonation.tres") as ChakraWordDef
	hud.on_nature_changed(ember)
	hud.on_carried_jutsu_changed([wall, infusion])
	hud.on_available_chakra_words_changed([ember_word])


func test_sage_scroll_shows_two_active_slots_and_tracks_affordability() -> void:
	assert_eq(hud.scroll_entry_count(), 2)
	hud.on_chakra_changed(100.0, 100.0)
	assert_true(hud.is_scroll_affordable(0))
	assert_true(hud.is_scroll_affordable(1))

	# 25 chakra: Wall (30) unaffordable, Martial Infusion (20) affordable.
	hud.on_chakra_changed(25.0, 100.0)
	assert_false(hud.is_scroll_affordable(0))
	assert_true(hud.is_scroll_affordable(1))

	# 5 chakra: both unaffordable.
	hud.on_chakra_changed(5.0, 100.0)
	assert_false(hud.is_scroll_affordable(0))
	assert_false(hud.is_scroll_affordable(1))


func test_chakra_bar_flashes_on_insufficient() -> void:
	assert_false(hud.is_chakra_flashing())
	hud.on_chakra_insufficient(30.0)
	assert_true(hud.is_chakra_flashing())


func test_sign_trail_appends_clears_and_shakes_on_fizzle() -> void:
	hud.on_weave_started(WeaveResult.Mode.SINGLE)
	hud.on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
	hud.on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.RIGHT)
	assert_eq(hud.trail_text(), "↑  →")

	var w := WeaveResult.new()
	hud.on_jutsu_fizzled(w, &"wrong_recipe")
	assert_true(hud.is_trail_shaking())

	hud.on_weave_cancelled()
	assert_false(hud.is_trail_shaking())
	assert_eq(hud.trail_text(), "")


func test_sage_scroll_displays_active_and_empowered_chakra_word_and_infusion() -> void:
	assert_eq(hud.active_chakra_word_name(), "")
	hud.on_chakra_word_changed(ember_word, false, 8.0, 8.0)
	assert_eq(hud.active_chakra_word_name(), ember_word.display_name)
	assert_false(hud.is_active_chakra_word_empowered())

	hud.on_chakra_word_changed(ember_word, true, 12.0, 12.0)
	assert_true(hud.is_active_chakra_word_empowered())

	hud.on_infusion_changed(5.0)
	assert_true(hud._infusion_label.text.contains("INFUSED 5.0s"))
	hud.on_chakra_word_changed(null, false, 0.0, 0.0)
	assert_eq(hud.active_chakra_word_name(), "")
	assert_true(hud._infusion_label.text.contains("INFUSED 5.0s"))
