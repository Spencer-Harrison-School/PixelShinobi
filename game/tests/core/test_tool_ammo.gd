extends GutTest

var ammo: ToolAmmo


func before_each() -> void:
	ammo = ToolAmmo.new()
	ammo.configure(3, 3.5)


func test_each_throw_starts_its_own_recharge() -> void:
	var first: int = ammo.spend()
	ammo.advance(1.0)
	var second: int = ammo.spend()
	ammo.advance(2.5)
	assert_false(ammo.is_spent(first))
	assert_true(ammo.is_spent(second))
	assert_eq(ammo.available(), 2)
	assert_almost_eq(ammo.remaining(second), 1.0, 0.001)


func test_pickup_skips_only_its_own_timer() -> void:
	var first: int = ammo.spend()
	var second: int = ammo.spend()
	assert_true(ammo.return_item(first))
	assert_false(ammo.return_item(first), "duplicate pickup cannot grant ammo")
	assert_eq(ammo.available(), 2)
	assert_true(ammo.is_spent(second))


func test_empty_pool_cannot_overspend() -> void:
	for index: int in 3:
		assert_gt(ammo.spend(), 0)
	assert_eq(ammo.spend(), -1)
	assert_eq(ammo.available(), 0)


func test_expired_pickup_cannot_restore_a_new_throw() -> void:
	var stale: int = ammo.spend()
	ammo.advance(3.5)
	var current: int = ammo.spend()
	assert_ne(stale, current)
	assert_false(ammo.return_item(stale))
	assert_true(ammo.is_spent(current))


func test_reconfigure_invalidates_old_tokens() -> void:
	var stale: int = ammo.spend()
	ammo.configure(8, 1.75)
	var current: int = ammo.spend()
	assert_false(ammo.return_item(stale))
	assert_true(ammo.is_spent(current))
	assert_eq(ammo.available(), 7)


func test_invalid_time_does_not_recharge() -> void:
	var item: int = ammo.spend()
	for delta: float in [-1.0, NAN, INF, 0.0]:
		ammo.advance(delta)
	assert_eq(ammo.remaining(item), 3.5)


func test_recharge_reports_the_final_count() -> void:
	watch_signals(ammo)
	ammo.spend()
	ammo.advance(4.0)
	assert_signal_emit_count(ammo, "changed", 2)
	assert_signal_emitted_with_parameters(ammo, "changed", [3, 3], 1)


func test_tool_buffer_keeps_chain_and_can_return_to_light_two() -> void:
	var router := ToolCombatRouter.new()
	router.set_style(load("res://data/taijutsu/wind_step.tres") as TaijutsuStyle)
	var tool: NinjaToolDef = NinjaToolDef.find(&"kunai")
	assert_true(router.press_light())
	var first: TaijutsuMove = router.current_move
	router.advance(first.startup + first.active - 0.01)
	assert_false(router.request_tool(tool.link_move), "Y buffers during the light")
	router.advance(first.transition_time + 0.02)
	assert_eq(router.current_move, tool.link_move)
	assert_eq(router.chain_position, 1)
	router.advance(tool.link_move.total_time() + 0.01)
	assert_true(router.press_light())
	assert_eq(router.current_move, router.style.moves[1])


func test_dash_cancellation_clears_buffer_without_losing_chain() -> void:
	var router := ToolCombatRouter.new()
	router.set_style(load("res://data/taijutsu/wind_step.tres") as TaijutsuStyle)
	router.press_light()
	router.request_tool(NinjaToolDef.find(&"kunai").link_move)
	router.cancel_all(true)
	router.advance(2.0)
	assert_false(router.is_attacking())
	assert_eq(router.chain_position, 1)
