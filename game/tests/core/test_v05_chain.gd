extends GutTest

const WIND: TaijutsuStyle = preload("res://data/taijutsu/wind_step.tres")
const PALM: TaijutsuStyle = preload("res://data/taijutsu/gentle_palm.tres")

func test_both_styles_have_three_ordered_lights() -> void:
	for style: TaijutsuStyle in [WIND, PALM]:
		assert_eq(style.moves.size(), 3)
		assert_true(style.validation_errors().is_empty())
		var router := TaijutsuRouter.new(style)
		for i: int in 6:
			assert_true(router.press_light())
			assert_eq(router.current_move, style.moves[i % 3])
			router.advance(router.current_move.total_time())

func test_dash_cancel_preserves_next_light_and_discards_buffer() -> void:
	var router := TaijutsuRouter.new(WIND)
	router.press_light()
	router.press_light()
	router.cancel_all(true)
	assert_false(router.has_buffered_input())
	router.advance_chain_clock(0.2)
	router.press_light()
	assert_eq(router.current_move, WIND.moves[1])

func test_tools_refresh_idle_clock_without_advancing_light() -> void:
	var router := TaijutsuRouter.new(WIND)
	router.press_light()
	router.cancel_all(true)
	router.advance_chain_clock(0.7)
	router.note_attack_input()
	router.advance_chain_clock(0.7)
	router.press_light()
	assert_eq(router.current_move, WIND.moves[1])

func test_router_idle_timeout_resets_the_chain() -> void:
	var router := TaijutsuRouter.new(WIND)
	router.press_light()
	router.cancel_all(true)
	router.advance_chain_clock(WIND.chain_idle_timeout + 0.001)
	router.press_light()
	assert_eq(router.current_move, WIND.moves[0])

func test_chain_timeout_uses_style_tuning_and_ignores_invalid_delta() -> void:
	var style: TaijutsuStyle = WIND.duplicate() as TaijutsuStyle
	style.chain_idle_timeout = 1.5
	var router := TaijutsuRouter.new(style)
	router.press_light()
	router.advance_chain_clock(NAN)
	router.advance_chain_clock(-1.0)
	router.advance_chain_clock(1.0)
	assert_eq(router.chain_position, 1)
	router.advance_chain_clock(0.5)
	assert_eq(router.chain_position, 0)

func test_changing_style_and_hard_cancel_reset_chain() -> void:
	var router := TaijutsuRouter.new(WIND)
	router.press_light()
	router.set_style(PALM)
	router.press_light()
	assert_eq(router.current_move, PALM.moves[0])
	router.cancel_all()
	assert_eq(router.chain_position, 0)

func test_lt_and_rt_only_collect_right_hand_signs() -> void:
	GameInput.ensure_actions()
	var weave := WeaveInput.new()
	add_child_autofree(weave)
	weave.set_physics_process(false)
	var released: Array[WeaveResult] = []
	weave.weave_released.connect(func(result: WeaveResult) -> void: released.append(result))
	weave.lt = 1.0
	weave.rt = 1.0
	weave._step()
	weave._step() # Center sample arms the flick detector.
	weave.left_stick = Vector2.UP
	weave.right_stick = Vector2.RIGHT
	weave._step()
	weave.right_stick = Vector2.ZERO
	weave.rt = 0.0
	weave._step()
	assert_eq(released.size(), 1)
	assert_eq(released[0].mode, WeaveResult.Mode.SINGLE)
	assert_eq(released[0].right, [Sign.RIGHT])
	assert_true(released[0].left.is_empty())

func test_tool_actions_are_bound_and_heavy_is_absent() -> void:
	GameInput.ensure_actions()
	assert_false(InputMap.has_action(&"heavy"))
	for action: StringName in [GameInput.TOOL_LINK, GameInput.TOOL_THROW, GameInput.WIRE]:
		assert_true(InputMap.has_action(action))
		assert_eq(InputMap.action_get_events(action).size(), 2)
