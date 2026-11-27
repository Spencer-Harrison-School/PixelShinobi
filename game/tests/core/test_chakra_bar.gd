extends GutTest

var bar: ChakraBar


func before_each() -> void:
	bar = ChakraBar.new()
	bar.recharge_rate = 0.0
	watch_signals(bar)


func test_recharge_tracks_elapsed_time_and_caps() -> void:
	bar.spend(90.0)
	bar.recharge_rate = 4.0
	bar.advance(2.5)
	assert_eq(bar.current, 20.0)
	bar.advance(100.0)
	assert_eq(bar.current, bar.maximum)


func test_flow_diminishes_per_target_and_caps_actual_gain() -> void:
	bar.spend(100.0)
	bar.diminishing_factor = 0.5
	assert_eq(bar.flow(20.0, 11), 20.0)
	assert_eq(bar.flow(20.0, 11), 10.0)
	assert_eq(bar.flow(20.0, 12), 20.0)
	assert_eq(bar.flow(200.0, 13), 50.0)
	assert_eq(bar.current, 100.0)


func test_target_reset_uses_time_since_last_hit() -> void:
	bar.spend(100.0)
	bar.diminishing_factor = 0.5
	bar.diminishing_reset_time = 2.0
	bar.flow(10.0, 1)
	bar.advance(1.5)
	assert_eq(bar.flow(10.0, 1), 5.0)
	bar.advance(1.5)
	assert_eq(bar.flow(10.0, 1), 2.5)
	bar.advance(2.0)
	assert_eq(bar.flow(10.0, 1), 10.0)


func test_targets_expire_independently() -> void:
	bar.spend(100.0)
	bar.diminishing_factor = 0.5
	bar.diminishing_reset_time = 2.0
	bar.flow(10.0, 1)
	bar.advance(1.0)
	bar.flow(10.0, 2)
	bar.advance(1.0)
	assert_eq(bar.flow(10.0, 1), 10.0)
	assert_eq(bar.flow(10.0, 2), 5.0)


func test_hit_and_finisher_use_exported_amounts() -> void:
	bar.spend(100.0)
	bar.flow_per_hit = 4.0
	bar.finisher_bonus = 7.0
	assert_eq(bar.flow_hit(1), 4.0)
	assert_eq(bar.flow_hit(2, true), 11.0)


func test_spend_is_atomic_and_emits_outcome() -> void:
	assert_true(bar.spend(75.0))
	assert_eq(bar.current, 25.0)
	assert_signal_emitted_with_parameters(bar, "spent", [75.0])
	assert_signal_emitted_with_parameters(bar, "changed", [25.0, 100.0])
	assert_false(bar.spend(26.0))
	assert_eq(bar.current, 25.0)
	assert_signal_emitted_with_parameters(bar, "insufficient", [26.0])
	assert_true(bar.spend(25.0))
	assert_eq(bar.current, 0.0)


func test_fizzle_uses_exported_cost() -> void:
	bar.fizzle_cost = 3.0
	assert_true(bar.fizzle())
	assert_eq(bar.current, 97.0)
	bar.spend(96.0)
	assert_false(bar.fizzle())
	assert_eq(bar.current, 1.0)


func test_weaving_pauses_gains_and_resumes_after_release() -> void:
	bar.spend(100.0)
	bar.recharge_rate = 4.0
	bar.set_weaving(true)
	bar.advance(10.0)
	assert_eq(bar.flow_hit(1), 0.0)
	assert_eq(bar.current, 0.0)
	bar.set_weaving(false)
	bar.advance(0.5)
	assert_eq(bar.current, 2.0)
	assert_eq(bar.flow_hit(1), bar.flow_per_hit)


func test_reset_clock_keeps_running_while_weaving() -> void:
	bar.spend(100.0)
	bar.flow(10.0, 1)
	bar.set_weaving(true)
	bar.advance(bar.diminishing_reset_time)
	bar.set_weaving(false)
	assert_eq(bar.flow(10.0, 1), 10.0)


func test_capacity_reduction_clamps_and_notifies() -> void:
	bar.maximum = 40.0
	assert_eq(bar.current, 40.0)
	assert_signal_emitted_with_parameters(bar, "changed", [40.0, 40.0])
	bar.maximum = -1.0
	assert_eq(bar.current, 0.0)
	assert_eq(bar.maximum, 0.0)


func test_invalid_values_do_not_create_or_destroy_chakra() -> void:
	bar.spend(50.0)
	assert_false(bar.spend(-5.0))
	assert_false(bar.spend(INF))
	assert_false(bar.spend(NAN))
	assert_eq(bar.flow(-10.0, 1), 0.0)
	assert_eq(bar.flow(INF, 1), 0.0)
	bar.advance(-1.0)
	bar.advance(NAN)
	assert_eq(bar.current, 50.0)


func test_zero_reset_time_disables_diminishing_returns() -> void:
	bar.spend(100.0)
	bar.diminishing_reset_time = 0.0
	assert_eq(bar.flow(10.0, 1), 10.0)
	assert_eq(bar.flow(10.0, 1), 10.0)
