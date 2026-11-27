extends GutTest
## StatusSet: applying, stacking and expiring statuses.

var set: StatusSet


func before_each() -> void:
	set = StatusSet.new()


func test_apply_and_query() -> void:
	set.apply(StatusSet.burning(3.0, 4.0))
	assert_true(set.has(StatusSet.BURNING))
	assert_eq(set.remaining(StatusSet.BURNING), 3.0)
	assert_eq(set.dps(StatusSet.BURNING), 4.0)
	assert_false(set.has(StatusSet.SOAKED))


func test_reapply_refreshes_but_does_not_stack() -> void:
	set.apply(StatusSet.burning(3.0, 4.0))
	set.tick(2.0)
	set.apply(StatusSet.burning(2.0, 2.0))
	assert_almost_eq(set.remaining(StatusSet.BURNING), 2.0, 0.0001, "longer of 1s left and 2s new")
	assert_eq(set.dps(StatusSet.BURNING), 4.0, "keeps the stronger dps")
	set.apply(StatusSet.burning(0.5, 6.0))
	assert_almost_eq(set.remaining(StatusSet.BURNING), 2.0, 0.0001, "a shorter reapply doesn't cut it")
	assert_eq(set.dps(StatusSet.BURNING), 6.0)
	assert_eq(set.ids().size(), 1)


func test_burn_deals_damage_over_time() -> void:
	set.apply(StatusSet.burning(3.0, 4.0))
	var total := 0.0
	for i in 60:
		total += set.tick(0.1)
	assert_almost_eq(total, 12.0, 0.001, "4 dps for 3 s, and nothing after")


func test_last_partial_tick_only_counts_remaining_time() -> void:
	set.apply(StatusSet.burning(0.25, 10.0))
	assert_almost_eq(set.tick(1.0), 2.5, 0.0001)


func test_statuses_expire_with_signal() -> void:
	set.apply(StatusSet.soaked(1.0))
	watch_signals(set)
	set.tick(0.6)
	assert_true(set.has(StatusSet.SOAKED))
	assert_signal_not_emitted(set, "status_expired")
	set.tick(0.6)
	assert_false(set.has(StatusSet.SOAKED))
	assert_signal_emitted_with_parameters(set, "status_expired", [StatusSet.SOAKED])


func test_added_signal_fires_once_per_new_status() -> void:
	watch_signals(set)
	set.apply(StatusSet.soaked(1.0))
	set.apply(StatusSet.soaked(2.0))
	assert_signal_emit_count(set, "status_added", 1)


func test_slow_and_stun_change_move_speed() -> void:
	assert_eq(set.move_speed_factor(), 1.0)
	set.apply(StatusSet.slowed(2.0, 0.4))
	assert_almost_eq(set.move_speed_factor(), 0.6, 0.0001)
	set.apply(StatusSet.stunned(0.5))
	assert_true(set.is_stunned())
	assert_eq(set.move_speed_factor(), 0.0)
	set.tick(0.6)
	assert_false(set.is_stunned())
	assert_almost_eq(set.move_speed_factor(), 0.6, 0.0001)


func test_apply_hit_takes_every_status() -> void:
	var statuses: Array[Dictionary] = [StatusSet.burning(2.0, 1.0), StatusSet.soaked(3.0)]
	set.apply_hit(Hit.make(5.0, Vector3.ZERO, statuses))
	assert_true(set.has(StatusSet.BURNING))
	assert_true(set.has(StatusSet.SOAKED))


func test_invalid_statuses_are_ignored() -> void:
	set.apply({})
	set.apply(StatusSet.soaked(0.0))
	set.apply_hit({})
	assert_eq(set.ids().size(), 0)


func test_clear_expires_everything() -> void:
	set.apply(StatusSet.soaked(1.0))
	set.apply(StatusSet.stunned(1.0))
	watch_signals(set)
	set.clear()
	assert_eq(set.ids().size(), 0)
	assert_signal_emit_count(set, "status_expired", 2)
