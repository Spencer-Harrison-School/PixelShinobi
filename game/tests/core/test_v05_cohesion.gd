extends GutTest
## T-106: cross-system cohesion regression tests (state seams, tool ammo progress, HUD, icons, data).

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const FIRE: Nature = preload("res://data/natures/fire.tres")
const WATER: Nature = preload("res://data/natures/water.tres")
const LIGHTNING: Nature = preload("res://data/natures/lightning.tres")
const GENTLE_PALM: TaijutsuStyle = preload("res://data/taijutsu/gentle_palm.tres")
const WIND_STEP: TaijutsuStyle = preload("res://data/taijutsu/wind_step.tres")

var world: Node3D
var player: PlayerController


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	player = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	player.aim_assist_enabled = false
	player.gravity = 0.0
	world.add_child(player)
	player.set_physics_process(false)
	player.weave_input.set_physics_process(false)


func after_each() -> void:
	for action: StringName in [GameInput.WIRE, &"aim_right"]:
		Input.action_release(action)


func test_cast_jutsu_insufficient_chakra_does_not_cancel_attack_recovery() -> void:
	player.set_nature(FIRE)
	player.chakra_bar.spend(95.0)
	assert_true(player.trigger_light_attack())
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.startup + move.active + move.transition_time + 0.01)
	assert_eq(player.state, PlayerController.State.ATTACK)
	assert_true(player.taijutsu.can_cancel())
	assert_false(player.cast_jutsu_slot(0), "not enough chakra to cast")
	assert_eq(player.state, PlayerController.State.ATTACK, "failed cast must not silently cancel attack recovery")
	assert_true(player.taijutsu.is_attacking())


func test_weave_during_attack_preserves_light_chain() -> void:
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, GENTLE_PALM.moves[0])
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	assert_eq(player.state, PlayerController.State.WEAVE)
	player._on_weave_cancelled()
	assert_eq(player.state, PlayerController.State.MOVE)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, GENTLE_PALM.moves[1], "weaving mid-attack preserves light chain position")


func test_wire_drops_in_weave_and_hit_stun_and_catch_respects_state() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	assert_true(player.trigger_tool_throw())
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	var projectile: GiantShurikenProjectile = player._tool_projectiles.back() as GiantShurikenProjectile
	assert_not_null(projectile)
	player.taijutsu.advance(player.tool_definition.b_move.total_time())
	player.enable_player_input = true
	Input.action_press(GameInput.WIRE)
	Input.action_press(&"aim_right")
	player._update_tool_wire_input()
	assert_true(projectile.is_wire_held())
	# Entering HIT_STUN must release the wire instead of steering while stunned.
	player.take_hit(Hit.make(5.0))
	assert_eq(player.state, PlayerController.State.HIT_STUN)
	player._update_tool_wire_input()
	assert_false(projectile.is_wire_held(), "wire drops on hit-stun")
	# Catching while in HIT_STUN must not draw the giant shuriken into hand.
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	player.on_giant_shuriken_caught()
	assert_false(mount.is_drawn(&"giant_shuriken"), "catch does not snap tool into hand during hit-stun")


func test_v05_jutsu_have_icons_and_taijutsu_chakra_flow_is_five() -> void:
	for nat: Nature in [FIRE, WATER, LIGHTNING]:
		assert_not_null(nat.jutsu, "%s has a v0.5 jutsu" % nat.display_name)
		assert_not_null(nat.jutsu.icon, "%s jutsu has an icon" % nat.jutsu.display_name)
	for style: TaijutsuStyle in [WIND_STEP, GENTLE_PALM]:
		for move: TaijutsuMove in style.moves:
			assert_almost_eq(move.chakra_flow, 5.0, 0.001, "%s.%s grants 5 chakra" % [style.display_name, move.id])


func test_tool_ammo_progress_and_hud_style_and_power_recipes() -> void:
	var ammo := ToolAmmo.new()
	ammo.configure(2, 4.0)
	assert_almost_eq(ammo.next_recharge_remaining(), 0.0, 0.001)
	assert_almost_eq(ammo.next_recharge_progress(), 1.0, 0.001)
	ammo.spend()
	ammo.advance(1.0)
	assert_almost_eq(ammo.next_recharge_remaining(), 3.0, 0.001)
	assert_almost_eq(ammo.next_recharge_progress(), 0.25, 0.001)

	var hud := CombatHUD.new()
	add_child_autofree(hud)
	player.set_nature(FIRE)
	player.set_taijutsu_style(GENTLE_PALM)
	player.set_ninja_tool(&"sword")
	hud.bind_player(player)
	assert_true(hud._nature_label.text.contains("GENTLE PALM"), "HUD shows active taijutsu style")
	assert_true(hud._ammo_label.text.contains("SPIN"), "HUD labels sword B as SPIN")
	assert_true(hud._power_hint_label.text.contains("Might"), "HUD surfaces power-word recipes")
	assert_true(hud._power_hint_label.text.contains("Reach"), "HUD surfaces Reach recipe")


func test_arena_cycles_only_v05_natures() -> void:
	assert_eq(ArenaMainController.NATURE_PATHS.size(), 3)
	for path: String in ArenaMainController.NATURE_PATHS:
		var nat: Nature = load(path) as Nature
		assert_not_null(nat.jutsu, "Arena Tab cycle only includes v0.5 natures with jutsu")
