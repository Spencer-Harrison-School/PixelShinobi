class_name ToolCombatRouter
extends TaijutsuRouter
## Tool moves share the light router's clock, phase events, and X buffer. Starting a tool
## never advances or clears the light-chain position. No gameplay depends on animation.

var _tool_buffer: TaijutsuMove
var _tool_buffer_remaining: float = 0.0
## The actor rechecks inventory when a buffered B actually starts.
var can_start_tool: Callable
## The actor supplies continuous input. Timing and buffer expiry stay with this router.
var held_tool_move: TaijutsuMove
var hold_tool_active: bool = false
var held_elapsed: float = 0.0
var held_duration_limit: float = INF
var _held_time: float = 0.0


func advance(delta: float, buffer_delta: float = -1.0) -> void:
	if not is_finite(delta) or delta <= 0.0:
		super.advance(delta, buffer_delta)
		return
	var remaining: float = delta
	var total_travel: float = 0.0
	var buffer_scale: float = buffer_delta / delta if buffer_delta >= 0.0 else 1.0
	travel_delta = 0.0
	# Stop at every phase boundary, including when a buffer starts a different move.
	while remaining > 0.000001:
		if current_move == null:
			super.advance(remaining, remaining * buffer_scale)
			travel_delta += total_travel
			return
		if current_move == held_tool_move and phase == Phase.STARTUP and not hold_tool_active:
			# A short tap can release before the sweep connects; never deliver a late hit.
			phase = Phase.RECOVERY
			phase_elapsed = 0.0
			move_elapsed = current_move.startup + current_move.active
		if current_move == held_tool_move and is_active():
			if hold_tool_active:
				var hold_step: float = remaining
				if buffer_scale > 0.0:
					hold_step = minf(remaining, maxf(0.0, held_duration_limit - _held_time) / buffer_scale)
				held_elapsed += hold_step
				_held_time += hold_step * buffer_scale
				_expire_buffer(hold_step * buffer_scale)
				remaining -= hold_step
				if _held_time + 0.000001 < held_duration_limit:
					travel_delta = total_travel
					return
			# Release discards the remaining forward step and ends damage immediately.
			phase = Phase.RECOVERY
			phase_elapsed = 0.0
			move_elapsed = current_move.startup + current_move.active
			active_ended.emit(current_move)
			if remaining <= 0.000001:
				travel_delta = total_travel
				return
		if is_cancel_window_open() and _consume_buffer():
			continue
		var boundary: float = current_move.startup
		if phase == Phase.ACTIVE:
			boundary = current_move.active
		elif phase == Phase.RECOVERY:
			boundary = current_move.transition_time if phase_elapsed < current_move.transition_time else current_move.recovery
		var step: float = minf(remaining, maxf(0.000002, boundary - phase_elapsed))
		super.advance(step, step * buffer_scale)
		total_travel += travel_delta
		remaining -= step
	travel_delta = total_travel


func request_tool(move: TaijutsuMove) -> bool:
	if move == null or style == null:
		return false
	if not is_attacking() or is_cancel_window_open():
		return start_tool(move)
	_buffered_input = -1
	_buffer_remaining = 0.0
	_tool_buffer = move
	_tool_buffer_remaining = style.input_buffer
	note_attack_input()
	return false


func press(input: TaijutsuStyle.ComboInput) -> bool:
	_clear_tool_buffer()
	return super.press(input)


func cancel_all(preserve_chain: bool = false) -> void:
	_clear_tool_buffer()
	super.cancel_all(preserve_chain)


func _consume_buffer() -> bool:
	if _tool_buffer != null and _tool_buffer_remaining > 0.0:
		var pending: TaijutsuMove = _tool_buffer
		_clear_tool_buffer()
		return start_tool(pending)
	return super._consume_buffer()


func _expire_buffer(delta: float) -> void:
	super._expire_buffer(delta)
	_tool_buffer_remaining = maxf(0.0, _tool_buffer_remaining - delta)
	if _tool_buffer_remaining <= 0.0:
		_clear_tool_buffer()


func _clear_tool_buffer() -> void:
	_tool_buffer = null
	_tool_buffer_remaining = 0.0


func start_tool(move: TaijutsuMove) -> bool:
	if move == null or (is_attacking() and not is_cancel_window_open()):
		return false
	if can_start_tool.is_valid() and not can_start_tool.call(move):
		return false
	if is_active():
		active_ended.emit(current_move)
	current_move = move
	held_elapsed = 0.0
	_held_time = 0.0
	phase = Phase.STARTUP
	phase_elapsed = 0.0
	move_elapsed = 0.0
	travel_delta = 0.0
	_buffered_input = -1
	_buffer_remaining = 0.0
	_clear_tool_buffer()
	note_attack_input()
	move_started.emit(move)
	return true
