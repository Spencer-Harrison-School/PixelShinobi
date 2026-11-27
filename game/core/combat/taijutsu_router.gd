class_name TaijutsuRouter
extends RefCounted
## Pure taijutsu combo router & timing state machine (no nodes, no scene tree).
## Drives a TaijutsuStyle's combo tree (X X X, X X Y, X Y, hold Y, dash -> X) with cancel
## windows, input buffering, dash-strike windows, and rhythm-window detection.

enum Phase { IDLE, STARTUP, ACTIVE, RECOVERY }

signal move_started(move: TaijutsuMove, on_rhythm: bool)
signal active_started(move: TaijutsuMove)
signal active_ended(move: TaijutsuMove)
signal move_finished(move: TaijutsuMove)
signal charge_started
signal charge_ready
signal charge_cancelled

const DEFAULT_MOVE_ANIMATIONS: Dictionary[StringName, StringName] = {
	&"ws_step_kick": &"light_1",
	&"ws_wheel_kick": &"light_2",
	&"ws_gale_heel": &"light_3",
	&"ws_rising_crescent": &"launcher",
	&"ws_shoulder_breaker": &"guard_break",
	&"ws_cyclone_kick": &"charged_heavy",
	&"ws_swallow_dive": &"dash_strike",
}

var style: TaijutsuStyle
var phase: Phase = Phase.IDLE
var current_move: TaijutsuMove = null
var phase_elapsed: float = 0.0
var move_elapsed: float = 0.0

var _dash_window_remaining: float = 0.0
var _buffered_input: int = -1
var _buffer_remaining: float = 0.0
var _charging: bool = false
var _charge_elapsed: float = 0.0
var _charge_ready_emitted: bool = false
var _cancel_elapsed: float = 0.0
var _cancel_open: bool = false


func _init(p_style: TaijutsuStyle = null) -> void:
	style = p_style


func set_style(p_style: TaijutsuStyle) -> void:
	style = p_style
	cancel_all()


func is_attacking() -> bool:
	return phase != Phase.IDLE and current_move != null


func is_active() -> bool:
	return phase == Phase.ACTIVE and current_move != null


func is_charging() -> bool:
	return _charging


func is_charge_ready() -> bool:
	return _charging and style != null and _charge_elapsed >= maxf(0.0, style.charge_time)


func charge_progress() -> float:
	if not _charging or style == null or style.charge_time <= 0.0:
		return 0.0
	return clampf(_charge_elapsed / style.charge_time, 0.0, 1.0)


func is_armored() -> bool:
	return is_attacking() and current_move.armored


func is_cancel_window_open() -> bool:
	return _cancel_open and current_move != null


func can_dash_cancel() -> bool:
	return phase == Phase.IDLE or phase == Phase.RECOVERY or _charging


func lunge_speed() -> float:
	if current_move == null or current_move.lunge <= 0.0:
		return 0.0
	if phase != Phase.STARTUP and phase != Phase.ACTIVE:
		return 0.0
	var travel_time: float = maxf(current_move.startup + current_move.active, 0.001)
	return current_move.lunge / travel_time


func notify_dash_finished() -> void:
	if style == null:
		return
	_dash_window_remaining = maxf(0.0, style.dash_light_window)


func press_light() -> bool:
	if style == null:
		return false
	if _charging:
		_cancel_charge()
	if phase == Phase.IDLE:
		if _dash_window_remaining > 0.0 and style.root_dash_light != null:
			_dash_window_remaining = 0.0
			return _start_move(style.root_dash_light, false)
		var neutral: TaijutsuMove = style.move_for(TaijutsuStyle.ComboInput.LIGHT, null)
		if neutral != null:
			return _start_move(neutral, false)
		return false

	if _cancel_open:
		var next: TaijutsuMove = style.move_for(TaijutsuStyle.ComboInput.LIGHT, current_move)
		if next != null:
			return _start_move(next, _is_on_rhythm())
	_buffer(TaijutsuStyle.ComboInput.LIGHT)
	return false


func press_heavy() -> bool:
	if style == null:
		return false
	if phase == Phase.IDLE:
		if style.root_charge != null:
			_charging = true
			_charge_elapsed = 0.0
			_charge_ready_emitted = false
			charge_started.emit()
			if style.charge_time <= 0.0:
				_charge_ready_emitted = true
				charge_ready.emit()
			return true
		var neutral: TaijutsuMove = style.move_for(TaijutsuStyle.ComboInput.HEAVY, null)
		if neutral != null:
			return _start_move(neutral, false)
		return false

	if _cancel_open:
		var next: TaijutsuMove = style.move_for(TaijutsuStyle.ComboInput.HEAVY, current_move)
		if next != null:
			return _start_move(next, _is_on_rhythm())
	_buffer(TaijutsuStyle.ComboInput.HEAVY)
	return false


func release_heavy() -> bool:
	if not _charging or style == null:
		return false
	var ready: bool = _charge_elapsed >= maxf(0.0, style.charge_time)
	_charging = false
	_charge_elapsed = 0.0
	_charge_ready_emitted = false
	if ready and style.root_charge != null:
		return _start_move(style.root_charge, false)
	if style.root_heavy != null:
		return _start_move(style.root_heavy, false)
	charge_cancelled.emit()
	return false


func cancel_all() -> void:
	if _charging:
		_cancel_charge()
	var had_active: bool = (phase == Phase.ACTIVE and current_move != null)
	var prev: TaijutsuMove = current_move
	phase = Phase.IDLE
	current_move = null
	phase_elapsed = 0.0
	move_elapsed = 0.0
	_cancel_open = false
	_cancel_elapsed = 0.0
	_buffered_input = -1
	_buffer_remaining = 0.0
	if had_active and prev != null:
		active_ended.emit(prev)


func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return

	if _dash_window_remaining > 0.0:
		_dash_window_remaining = maxf(0.0, _dash_window_remaining - delta)

	if _buffer_remaining > 0.0:
		_buffer_remaining = maxf(0.0, _buffer_remaining - delta)
		if _buffer_remaining <= 0.0:
			_buffered_input = -1

	if _charging and style != null:
		_charge_elapsed += delta
		if not _charge_ready_emitted and _charge_elapsed >= maxf(0.0, style.charge_time):
			_charge_ready_emitted = true
			charge_ready.emit()
		return

	if phase == Phase.IDLE or current_move == null:
		return

	var remaining: float = delta
	var safety: int = 0
	while remaining > 0.0 and phase != Phase.IDLE and current_move != null and safety < 8:
		safety += 1
		match phase:
			Phase.STARTUP:
				var need: float = maxf(0.0, current_move.startup - phase_elapsed)
				var step: float = minf(remaining, need)
				phase_elapsed += step
				move_elapsed += step
				remaining -= step
				if phase_elapsed + 0.00001 >= current_move.startup:
					phase = Phase.ACTIVE
					phase_elapsed = 0.0
					active_started.emit(current_move)
			Phase.ACTIVE:
				var need: float = maxf(0.0, current_move.active - phase_elapsed)
				var step: float = minf(remaining, need)
				phase_elapsed += step
				move_elapsed += step
				remaining -= step
				if phase_elapsed + 0.00001 >= current_move.active:
					var finished_active: TaijutsuMove = current_move
					phase = Phase.RECOVERY
					phase_elapsed = 0.0
					_cancel_open = current_move.cancel_window > 0.0
					_cancel_elapsed = 0.0
					active_ended.emit(finished_active)
					if _try_consume_buffer():
						continue
			Phase.RECOVERY:
				var recovery_dur: float = maxf(current_move.recovery, current_move.cancel_window)
				var need: float = maxf(0.0, recovery_dur - phase_elapsed)
				var step: float = minf(remaining, need)
				phase_elapsed += step
				move_elapsed += step
				if _cancel_open:
					_cancel_elapsed += step
					if _cancel_elapsed > current_move.cancel_window + 0.00001:
						_cancel_open = false
				remaining -= step
				if _cancel_open and _try_consume_buffer():
					continue
				if phase_elapsed + 0.00001 >= recovery_dur:
					var done_move: TaijutsuMove = current_move
					phase = Phase.IDLE
					current_move = null
					phase_elapsed = 0.0
					move_elapsed = 0.0
					_cancel_open = false
					_cancel_elapsed = 0.0
					move_finished.emit(done_move)
					if _try_consume_neutral_buffer():
						continue


static func animation_for_move(move: TaijutsuMove) -> StringName:
	if move == null:
		return &"light_1"
	if DEFAULT_MOVE_ANIMATIONS.has(move.id):
		return DEFAULT_MOVE_ANIMATIONS[move.id]
	if move.is_finisher:
		return &"light_3"
	if move.breaks_guard:
		return &"guard_break"
	if move.launch > 0.0:
		return &"launcher"
	return &"light_1"


func _start_move(move: TaijutsuMove, on_rhythm: bool) -> bool:
	if move == null:
		return false
	current_move = move
	phase = Phase.STARTUP
	phase_elapsed = 0.0
	move_elapsed = 0.0
	_cancel_open = false
	_cancel_elapsed = 0.0
	_buffered_input = -1
	_buffer_remaining = 0.0
	move_started.emit(move, on_rhythm)
	if move.startup <= 0.0:
		phase = Phase.ACTIVE
		active_started.emit(move)
	return true


func _buffer(input: TaijutsuStyle.ComboInput) -> void:
	if style == null or style.input_buffer <= 0.0:
		return
	_buffered_input = int(input)
	_buffer_remaining = style.input_buffer


func _try_consume_buffer() -> bool:
	if _buffered_input < 0 or style == null or current_move == null or not _cancel_open:
		return false
	var input_enum: TaijutsuStyle.ComboInput = _buffered_input as TaijutsuStyle.ComboInput
	var next: TaijutsuMove = style.move_for(input_enum, current_move)
	if next == null:
		return false
	return _start_move(next, _is_on_rhythm())


func _try_consume_neutral_buffer() -> bool:
	if _buffered_input < 0 or style == null:
		return false
	var input_enum: TaijutsuStyle.ComboInput = _buffered_input as TaijutsuStyle.ComboInput
	if input_enum == TaijutsuStyle.ComboInput.LIGHT:
		var neutral: TaijutsuMove = style.move_for(TaijutsuStyle.ComboInput.LIGHT, null)
		if neutral != null:
			return _start_move(neutral, false)
	return false


func _is_on_rhythm() -> bool:
	if current_move == null or current_move.rhythm_window <= 0.0:
		return false
	return _cancel_open and _cancel_elapsed <= current_move.rhythm_window


func _cancel_charge() -> void:
	_charging = false
	_charge_elapsed = 0.0
	_charge_ready_emitted = false
	charge_cancelled.emit()
