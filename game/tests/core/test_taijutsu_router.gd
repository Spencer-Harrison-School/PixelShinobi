extends GutTest
var style: TaijutsuStyle
var router: TaijutsuRouter

func before_each() -> void:
	style = load("res://data/taijutsu/wind_step.tres") as TaijutsuStyle
	router = TaijutsuRouter.new(style)

func transition() -> void:
	router.advance(router.current_move.startup + router.current_move.active + router.current_move.transition_time + 0.001)

func test_library_has_valid_light_chain() -> void:
	assert_eq(style.validation_errors().size(), 0)

func test_repeated_light_inputs_keep_offensive_cancel_windows() -> void:
	for input: int in [0, 0, 0, 0, 0, 0, 0]:
		assert_true(router.press(input as TaijutsuStyle.ComboInput))
		assert_eq(int(router.current_move.input), input)
		assert_true(router.can_dash_cancel(), "Dash cancel is always available defensively (T-060)")
		assert_false(router.is_cancel_window_open(), "Offensive cancel stays closed during startup")
		transition()
		assert_true(router.can_dash_cancel())
		assert_true(router.is_cancel_window_open())

func test_selection_is_deterministic_and_avoids_recent_repeat() -> void:
	router.press_light()
	var first: StringName = router.current_move.id
	transition()
	router.press_light()
	assert_ne(router.current_move.id, first)
	var other := TaijutsuRouter.new(style)
	other.press_light()
	assert_eq(other.current_move.id, first)

func test_repeated_buffered_presses_start_one_followup() -> void:
	router.press_light()
	router.advance(router.current_move.startup)
	router.press_light()
	router.press_light()
	router.advance(router.current_move.active + router.current_move.transition_time + 0.001)
	assert_eq(router.current_move.input, TaijutsuStyle.ComboInput.LIGHT)

func test_expired_buffer_does_not_start_an_attack() -> void:
	router.chain_position = 2
	router.press_light()
	router.press_light()
	router.advance(2.0)
	assert_false(router.is_attacking())

func test_cancel_clears_buffer_and_history() -> void:
	router.press_light()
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
	coarse.press_light()
	fine.press_light()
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


func test_dash_cancel_allowed_in_startup_active_and_recovery() -> void:
	assert_true(router.can_dash_cancel(), "IDLE")
	router.press_light()
	assert_eq(router.phase, TaijutsuRouter.Phase.STARTUP)
	assert_true(router.can_dash_cancel(), "STARTUP")
	assert_false(router.is_cancel_window_open(), "Light keeps startup")
	router.advance(router.current_move.startup + 0.001)
	assert_eq(router.phase, TaijutsuRouter.Phase.ACTIVE)
	assert_true(router.can_dash_cancel(), "ACTIVE")
	assert_false(router.is_cancel_window_open(), "Light keeps active frames")
	router.advance(router.current_move.active)
	assert_eq(router.phase, TaijutsuRouter.Phase.RECOVERY)
	assert_true(router.can_dash_cancel(), "RECOVERY")


func test_mashing_consumes_buffer_once_and_dash_out_of_startup_clears_it() -> void:
	var starts: Array[StringName] = []
	var actives: Array[StringName] = []
	router.move_started.connect(func(m: TaijutsuMove) -> void: starts.append(m.id))
	router.active_started.connect(func(m: TaijutsuMove) -> void: actives.append(m.id))

	# Mash 5 times during startup/active: only ONE follow-up fires when transition_time opens.
	assert_true(router.press_light())
	var first_move: TaijutsuMove = router.current_move
	router.advance(first_move.startup * 0.5)
	for _i: int in 5:
		assert_false(router.press_light())
	assert_true(router.has_buffered_input())
	router.advance(first_move.total_time() + 2.0)
	assert_eq(starts.size(), 2, "Mashing must queue at most one follow-up")
	assert_eq(router.phase, TaijutsuRouter.Phase.IDLE)

	# Now mash during startup and dash-cancel out of startup: zero active frames, buffer cleared.
	starts.clear()
	actives.clear()
	assert_true(router.press_light())
	router.advance(router.current_move.startup * 0.5)
	assert_false(router.press_light())
	assert_false(router.press_light())
	assert_true(router.has_buffered_input())
	router.cancel_all()
	assert_false(router.has_buffered_input())
	assert_eq(router.phase, TaijutsuRouter.Phase.IDLE)
	router.advance(2.0)
	assert_true(actives.is_empty(), "Dash out of startup never reaches active frames")
	assert_eq(starts.size(), 1, "No buffered follow-up starts after dash cancel")


func test_default_blend_time_is_zero_and_validates_non_negative() -> void:
	var fresh := TaijutsuMove.new()
	assert_eq(fresh.blend_time, 0.0)
	for path: String in ["wind_step", "gentle_palm"]:
		var loaded: TaijutsuStyle = load("res://data/taijutsu/%s.tres" % path) as TaijutsuStyle
		for move: TaijutsuMove in loaded.moves:
			assert_eq(move.blend_time, 0.0, "%s/%s defaults to instant startup" % [path, move.id])
	var bad_style := TaijutsuStyle.new()
	var bad_move := TaijutsuMove.new()
	bad_move.id = &"bad_blend"
	bad_move.animation = &"light_1"
	bad_move.blend_time = -0.05
	bad_style.moves = [bad_move]
	assert_false(bad_style.validation_errors().is_empty())
