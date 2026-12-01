class_name ToolCombatRouter
extends TaijutsuRouter
## Tool moves share the light router's clock, phase events, and X buffer. Starting a tool
## never advances or clears the light-chain position. No gameplay depends on animation.

var _tool_buffer: TaijutsuMove
var _tool_buffer_remaining: float = 0.0
## The actor rechecks inventory when a buffered B actually starts.
var can_start_tool: Callable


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
