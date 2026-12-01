class_name ChakraBar
extends RefCounted
## Pure chakra logic; the owning combat node calls advance(delta) each tick.
## Flow is paused during weaving, just like passive recharge.

signal changed(current: float, maximum: float)
signal spent(amount: float)
signal insufficient(cost: float)

@export var maximum: float = 100.0:
	set(value):
		maximum = maxf(0.0, value) if is_finite(value) else 0.0
		_current = minf(_current, maximum)
		changed.emit(_current, maximum)
@export var recharge_rate: float = 3.0
@export var flow_per_hit: float = 5.0
@export_range(0.0, 1.0) var diminishing_factor: float = 0.65
@export var diminishing_reset_time: float = 2.0
@export var fizzle_cost: float = 2.0

var current: float:
	get:
		return _current
var weaving: bool:
	get:
		return _weaving

var _current: float = 100.0
var _weaving: bool = false
var _target_hits: Dictionary[int, int] = {}
var _target_idle: Dictionary[int, float] = {}


func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	for target_id: int in _target_idle.keys():
		_target_idle[target_id] += delta
		if _target_idle[target_id] >= maxf(0.0, diminishing_reset_time):
			_target_idle.erase(target_id)
			_target_hits.erase(target_id)
	if not _weaving:
		_add(maxf(0.0, recharge_rate) * delta)


func set_weaving(value: bool) -> void:
	_weaving = value


## Returns the actual gain after diminishing returns and the cap.
func flow(amount: float, target_id: int) -> float:
	if _weaving or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var hits: int = _target_hits.get(target_id, 0) if diminishing_reset_time > 0.0 else 0
	var gain: float = amount * pow(clampf(diminishing_factor, 0.0, 1.0), hits)
	_target_hits[target_id] = hits + 1
	_target_idle[target_id] = 0.0
	return _add(gain)


## Convenience path for ordinary taijutsu; explicit move amounts can call flow().
func flow_hit(target_id: int) -> float:
	return flow(maxf(0.0, flow_per_hit), target_id)


## Bonus chakra entry point for enhancements (e.g. Water's Chakra Flow, T-085).
## When `apply_diminishing` is false, skips the per-target ×0.65 diminishing curve.
func grant_bonus(amount: float, target_id: int = 0, apply_diminishing: bool = false) -> float:
	if _weaving or not is_finite(amount) or amount <= 0.0:
		return 0.0
	if apply_diminishing:
		return flow(amount, target_id)
	return _add(amount)


func spend(cost: float) -> bool:
	if not is_finite(cost) or cost < 0.0:
		return false
	if cost > _current:
		insufficient.emit(cost)
		return false
	_set_current(_current - cost)
	spent.emit(cost)
	return true


func fizzle() -> bool:
	return spend(fizzle_cost)


func _add(amount: float) -> float:
	if not is_finite(amount) or amount <= 0.0:
		return 0.0
	var previous: float = _current
	_set_current(minf(maximum, _current + amount))
	return _current - previous


func _set_current(value: float) -> void:
	if value != _current:
		_current = value
		changed.emit(_current, maximum)
