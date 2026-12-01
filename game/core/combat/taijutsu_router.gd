class_name TaijutsuRouter
extends RefCounted
## Pure deterministic attack timing and one-slot input buffer. No scene access.
enum Phase { IDLE, STARTUP, ACTIVE, RECOVERY }
signal move_started(move: TaijutsuMove)
signal active_started(move: TaijutsuMove)
signal active_ended(move: TaijutsuMove)
signal move_finished(move: TaijutsuMove)
## Emitted before a phase boundary can finish this move or start a redirected follow-up.
signal travel_advanced(move: TaijutsuMove, distance: float)

var style: TaijutsuStyle
var phase: Phase = Phase.IDLE
var current_move: TaijutsuMove
var phase_elapsed: float = 0.0
var move_elapsed: float = 0.0
var travel_delta: float = 0.0
var context_distance: float = -1.0
var stance: StringName = &"neutral"
var history: Array[StringName] = []
var chain_position: int = 0
var chain_idle_remaining: float = 0.0
var _buffered_input: int = -1
var _buffer_remaining: float = 0.0

func _init(p_style: TaijutsuStyle = null) -> void:
	style = p_style

func set_style(p_style: TaijutsuStyle) -> void:
	cancel_all()
	style = p_style

func is_attacking() -> bool:
	return current_move != null

func is_active() -> bool:
	return phase == Phase.ACTIVE

func is_cancel_window_open() -> bool:
	return current_move != null and phase == Phase.RECOVERY and phase_elapsed + 0.000001 >= current_move.transition_time

## T-060: Defensive cancel (dash) can break out of startup, active frames, or recovery at any time.
func can_dash_cancel() -> bool:
	return true

func has_buffered_input() -> bool:
	return _buffered_input >= 0 and _buffer_remaining > 0.0

func press_light() -> bool:
	return press(TaijutsuStyle.ComboInput.LIGHT)

func press(input: TaijutsuStyle.ComboInput) -> bool:
	if style == null or input != TaijutsuStyle.ComboInput.LIGHT:
		return false
	note_attack_input()
	if phase == Phase.IDLE or is_cancel_window_open():
		return _start(input)
	_buffered_input = input
	_buffer_remaining = style.input_buffer
	return false

## Tools call this on accepted attack input, without advancing the light chain.
func note_attack_input() -> void:
	restart_chain_idle()

## Restarts the idle window. The player calls this when an action ends and it returns to Move
## (docs/tech/combat-model.md §5), so long actions never use up the window.
func restart_chain_idle() -> void:
	if style != null:
		chain_idle_remaining = style.chain_idle_timeout

## Actor time, separate from attack-speed scaling. The player only advances this while in Move.
func advance_chain_clock(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	chain_idle_remaining = maxf(0.0, chain_idle_remaining - delta)
	if chain_idle_remaining <= 0.0:
		chain_position = 0

func can_cancel() -> bool:
	return is_cancel_window_open()

func cancel_all(preserve_chain: bool = false) -> void:
	if not preserve_chain:
		chain_position = 0
		chain_idle_remaining = 0.0
	var previous: TaijutsuMove = current_move
	var was_active: bool = is_active()
	current_move = null
	phase = Phase.IDLE
	phase_elapsed = 0.0
	move_elapsed = 0.0
	_buffered_input = -1
	_buffer_remaining = 0.0
	stance = &"neutral"
	history.clear()
	if was_active:
		active_ended.emit(previous)

func _start(input: TaijutsuStyle.ComboInput) -> bool:
	var next_stance: StringName = current_move.exit_stance if current_move != null else stance
	var next: TaijutsuMove = TaijutsuSelector.chain_move(style, chain_position)
	if next == null:
		return false
	chain_position = (chain_position + 1) % style.moves.size()
	stance = next_stance
	current_move = next
	phase = Phase.STARTUP
	phase_elapsed = 0.0
	move_elapsed = 0.0
	_buffered_input = -1
	_buffer_remaining = 0.0
	history.append(next.id)
	while history.size() > maxi(0, style.history_length):
		history.pop_front()
	move_started.emit(next)
	return true

func _consume_buffer() -> bool:
	if _buffered_input < 0 or _buffer_remaining <= 0.0:
		return false
	return _start(_buffered_input as TaijutsuStyle.ComboInput)

func advance(delta: float, buffer_delta: float = -1.0) -> void:
	travel_delta = 0.0
	if not is_finite(delta) or delta <= 0.0:
		return
	var buf_scale: float = 1.0
	if is_finite(buffer_delta) and buffer_delta >= 0.0:
		buf_scale = buffer_delta / delta
	var remaining: float = delta
	# Advance to each phase/buffer boundary, making event ordering independent of tick size.
	while remaining > 0.000001:
		if phase == Phase.IDLE:
			_expire_buffer(remaining * buf_scale)
			return
		var duration: float = current_move.startup
		if phase == Phase.ACTIVE:
			duration = current_move.active
		elif phase == Phase.RECOVERY:
			duration = current_move.recovery
			if phase_elapsed < current_move.transition_time:
				duration = current_move.transition_time
		if is_cancel_window_open() and _consume_buffer():
			continue
		var step: float = minf(remaining, maxf(duration - phase_elapsed, 0.0))
		var distance: float = current_move.travel_at(move_elapsed + step) - current_move.travel_at(move_elapsed)
		travel_delta += distance
		if not is_zero_approx(distance):
			travel_advanced.emit(current_move, distance)
		phase_elapsed += step
		move_elapsed += step
		remaining -= step
		_expire_buffer(step * buf_scale)
		if phase_elapsed + 0.000001 < duration:
			return
		match phase:
			Phase.STARTUP:
				phase = Phase.ACTIVE
				phase_elapsed = 0.0
				active_started.emit(current_move)
			Phase.ACTIVE:
				phase = Phase.RECOVERY
				phase_elapsed = 0.0
				active_ended.emit(current_move)
			Phase.RECOVERY:
				if is_cancel_window_open() and _consume_buffer():
					continue
				if phase_elapsed + 0.000001 >= current_move.recovery:
					var done: TaijutsuMove = current_move
					current_move = null
					phase = Phase.IDLE
					phase_elapsed = 0.0
					move_elapsed = 0.0
					stance = &"neutral"
					history.clear()
					move_finished.emit(done)

func _expire_buffer(delta: float) -> void:
	_buffer_remaining = maxf(0.0, _buffer_remaining - delta)
	if _buffer_remaining <= 0.000001:
		_buffered_input = -1

static func animation_for_move(move: TaijutsuMove) -> StringName:
	return move.animation if move != null else &""
