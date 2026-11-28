extends GutTest

const HUD_SCENE: PackedScene = preload("res://ui/combat_hud.tscn")

var hud: CombatHUD
var bullet: JutsuDef
var wall: JutsuDef
var ember: Nature


func before_each() -> void:
	hud = HUD_SCENE.instantiate() as CombatHUD
	add_child_autofree(hud)
	bullet = load("res://data/jutsu/bullet.tres") as JutsuDef
	wall = load("res://data/jutsu/wall.tres") as JutsuDef
	ember = load("res://data/natures/ember.tres") as Nature
	hud.on_nature_changed(ember)
	hud.on_carried_jutsu_changed([bullet, wall])


func test_scroll_list_greys_out_unaffordable_jutsu() -> void:
	assert_eq(hud.scroll_entry_count(), 2)
	hud.on_chakra_changed(100.0, 100.0)
	assert_true(hud.is_scroll_affordable(0))
	assert_true(hud.is_scroll_affordable(1))

	# Drop chakra below Wall's cost while keeping Bullet affordable (or both below).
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

func test_preparation_and_infusion_are_visible_separately() -> void:
	var hud := CombatHUD.new()
	add_child_autofree(hud)
	hud.on_prepared_changed(preload("res://data/jutsu/infusion.tres"))
	hud.on_infusion_changed(5.0)
	assert_true(hud._prepared_label.text.contains("READY: Martial Infusion"))
	assert_true(hud._prepared_label.text.contains("INFUSED 5.0s"))
	hud.on_prepared_changed(null)
	assert_false(hud._prepared_label.text.contains("READY:"))
	assert_true(hud._prepared_label.text.contains("INFUSED 5.0s"))
