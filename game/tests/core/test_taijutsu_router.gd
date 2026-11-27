extends GutTest

var wind_step: TaijutsuStyle
var router: TaijutsuRouter


func before_each() -> void:
	wind_step = load("res://data/taijutsu/wind_step.tres") as TaijutsuStyle
	router = TaijutsuRouter.new(wind_step)


func test_wind_step_light_string_xxx_ends_in_finisher() -> void:
	assert_true(router.press_light())
	assert_eq(router.current_move.id, &"ws_step_kick")
	assert_eq(TaijutsuRouter.animation_for_move(router.current_move), &"light_1")

	# Advance into cancel window after startup + active.
	router.advance(router.current_move.startup + router.current_move.active + 0.01)
	assert_true(router.is_cancel_window_open())
	assert_true(router.press_light())
	assert_eq(router.current_move.id, &"ws_wheel_kick")
	assert_eq(TaijutsuRouter.animation_for_move(router.current_move), &"light_2")

	router.advance(router.current_move.startup + router.current_move.active + 0.01)
	assert_true(router.press_light())
	assert_eq(router.current_move.id, &"ws_gale_heel")
	assert_true(router.current_move.is_finisher)
	assert_eq(TaijutsuRouter.animation_for_move(router.current_move), &"light_3")


func test_wind_step_launcher_xxy() -> void:
	router.press_light()
	router.advance(router.current_move.startup + router.current_move.active + 0.01)
	router.press_light()
	router.advance(router.current_move.startup + router.current_move.active + 0.01)
	assert_true(router.press_heavy())
	assert_eq(router.current_move.id, &"ws_rising_crescent")
	assert_gt(router.current_move.launch, 0.0)
	assert_eq(TaijutsuRouter.animation_for_move(router.current_move), &"launcher")


func test_wind_step_guard_break_xy() -> void:
	router.press_light()
	router.advance(router.current_move.startup + router.current_move.active + 0.01)
	assert_true(router.press_heavy())
	assert_eq(router.current_move.id, &"ws_shoulder_breaker")
	assert_true(router.current_move.breaks_guard)
	assert_eq(TaijutsuRouter.animation_for_move(router.current_move), &"guard_break")


func test_wind_step_charged_heavy_hold_y() -> void:
	assert_true(router.press_heavy())
	assert_true(router.is_charging())
	assert_false(router.is_charge_ready())

	# Early release cancels without firing charge move.
	router.advance(wind_step.charge_time * 0.4)
	assert_false(router.release_heavy())
	assert_false(router.is_attacking())

	# Full hold fires Cyclone Kick.
	assert_true(router.press_heavy())
	router.advance(wind_step.charge_time + 0.02)
	assert_true(router.is_charge_ready())
	assert_true(router.release_heavy())
	assert_eq(router.current_move.id, &"ws_cyclone_kick")
	assert_eq(TaijutsuRouter.animation_for_move(router.current_move), &"charged_heavy")


func test_wind_step_dash_strike_and_window_expiry() -> void:
	router.notify_dash_finished()
	assert_true(router.press_light())
	assert_eq(router.current_move.id, &"ws_swallow_dive")
	assert_eq(TaijutsuRouter.animation_for_move(router.current_move), &"dash_strike")

	# After dash window expires, light returns to normal root_light.
	router.cancel_all()
	router.notify_dash_finished()
	router.advance(wind_step.dash_light_window + 0.05)
	assert_true(router.press_light())
	assert_eq(router.current_move.id, &"ws_step_kick")


func test_input_buffer_chains_when_cancel_window_opens() -> void:
	router.press_light()
	# Press light slightly before active ends (within 0.15s input buffer).
	router.advance(router.current_move.startup + 0.01)
	assert_true(router.is_active())
	router.press_light() # buffered
	assert_eq(router.current_move.id, &"ws_step_kick")

	# Advancing past active immediately chains into Wheel Kick.
	router.advance(router.current_move.active)
	assert_eq(router.current_move.id, &"ws_wheel_kick")


func test_dash_can_cancel_recovery_and_resets_state() -> void:
	router.press_light()
	assert_false(router.can_dash_cancel())
	router.advance(router.current_move.startup + router.current_move.active + 0.01)
	assert_true(router.can_dash_cancel())
	router.cancel_all()
	assert_false(router.is_attacking())
	assert_eq(router.phase, TaijutsuRouter.Phase.IDLE)


func test_rhythm_window_flags_timely_chain() -> void:
	var m1 := TaijutsuMove.new()
	m1.id = &"rhythm_1"
	m1.startup = 0.05
	m1.active = 0.05
	m1.recovery = 0.25
	m1.cancel_window = 0.25
	m1.rhythm_window = 0.10
	var m2 := TaijutsuMove.new()
	m2.id = &"rhythm_2"
	m1.next_light = m2
	var s := TaijutsuStyle.new()
	s.root_light = m1
	var r := TaijutsuRouter.new(s)

	var rhythm_hits: Array[bool] = []
	r.move_started.connect(func(_m: TaijutsuMove, on_rhythm: bool) -> void: rhythm_hits.append(on_rhythm))

	r.press_light()
	r.advance(0.14) # 0.04s into cancel window -> inside 0.10s rhythm_window
	r.press_light()
	assert_eq(rhythm_hits, [false, true])
