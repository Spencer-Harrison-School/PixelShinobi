extends GutTest
var style: TaijutsuStyle
var router: TaijutsuRouter

func before_each() -> void:
	style = load("res://data/taijutsu/wind_step.tres") as TaijutsuStyle
	router = TaijutsuRouter.new(style)

func transition() -> void:
	router.advance(router.current_move.startup + router.current_move.active + router.current_move.transition_time + 0.001)

func test_library_has_both_inputs_from_every_exit() -> void:
	assert_eq(style.validation_errors().size(), 0)

func test_arbitrary_mixed_inputs_never_require_a_sequence() -> void:
	for input: int in [1, 1, 0, 1, 0, 0, 0, 0, 1, 0, 1]:
		assert_true(router.press(input as TaijutsuStyle.ComboInput))
		assert_eq(int(router.current_move.input), input)
		assert_false(router.can_dash_cancel())
		transition()
		assert_true(router.can_dash_cancel())

func test_selection_is_deterministic_and_avoids_recent_repeat() -> void:
	router.press_light()
	var first: StringName = router.current_move.id
	transition()
	router.press_light()
	assert_ne(router.current_move.id, first)
	var other := TaijutsuRouter.new(style)
	other.press_light()
	assert_eq(other.current_move.id, first)

func test_latest_buffered_input_wins() -> void:
	router.press_light()
	router.advance(router.current_move.startup)
	router.press_light()
	router.press_heavy()
	router.advance(router.current_move.active + router.current_move.transition_time + 0.001)
	assert_eq(router.current_move.input, TaijutsuStyle.ComboInput.HEAVY)

func test_expired_buffer_does_not_start_an_attack() -> void:
	router.press_heavy()
	router.press_light()
	router.advance(2.0)
	assert_false(router.is_attacking())

func test_cancel_clears_buffer_and_history() -> void:
	router.press_heavy()
	router.press_light()
	router.cancel_all()
	router.advance(1.0)
	assert_eq(router.phase, TaijutsuRouter.Phase.IDLE)
	assert_true(router.history.is_empty())
	assert_eq(router.stance, &"neutral")

func test_distance_beats_history_and_asset_order() -> void:
	var close := TaijutsuMove.new()
	close.id = &"close"
	close.preferred_distance = Vector2(0.0, 0.8)
	var far := TaijutsuMove.new()
	far.id = &"far"
	far.preferred_distance = Vector2(1.0, 2.0)
	var library := TaijutsuStyle.new()
	library.moves = [far, close]
	assert_eq(TaijutsuSelector.choose(library, TaijutsuStyle.ComboInput.LIGHT, &"neutral", 0.4), close)
	assert_eq(TaijutsuSelector.choose(library, TaijutsuStyle.ComboInput.LIGHT, &"neutral", 1.6), far)
	library.moves.reverse()
	assert_eq(TaijutsuSelector.choose(library, TaijutsuStyle.ComboInput.LIGHT, &"neutral", 1.6), far)

func test_incompatible_pose_is_never_selected() -> void:
	var move := TaijutsuMove.new()
	move.id = &"restricted"
	move.entry_stances = [&"left"]
	var library := TaijutsuStyle.new()
	library.moves = [move]
	assert_null(TaijutsuSelector.choose(library, TaijutsuStyle.ComboInput.LIGHT))
	assert_false(library.validation_errors().is_empty())

func test_phase_events_and_travel_are_tick_size_independent() -> void:
	var coarse := TaijutsuRouter.new(style)
	var fine := TaijutsuRouter.new(style)
	coarse.press_heavy()
	fine.press_heavy()
	var a: Array[String] = []
	var b: Array[String] = []
	coarse.active_started.connect(func(_m: TaijutsuMove) -> void: a.append("active"))
	coarse.active_ended.connect(func(_m: TaijutsuMove) -> void: a.append("end"))
	fine.active_started.connect(func(_m: TaijutsuMove) -> void: b.append("active"))
	fine.active_ended.connect(func(_m: TaijutsuMove) -> void: b.append("end"))
	var distance: float = coarse.current_move.lunge
	coarse.advance(2.0)
	var traveled: float = 0.0
	for i: int in 200:
		fine.advance(0.01)
		traveled += fine.travel_delta
	assert_eq(a, b)
	assert_almost_eq(coarse.travel_delta, distance, 0.0001)
	assert_almost_eq(traveled, distance, 0.0001)

func test_invalid_delta_is_ignored() -> void:
	router.press_light()
	router.advance(NAN)
	router.advance(-1.0)
	assert_eq(router.move_elapsed, 0.0)
