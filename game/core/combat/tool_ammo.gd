class_name ToolAmmo
extends RefCounted
## One independent recharge timer per spent item. Tokens never repeat, so a late pickup
## cannot return a newer throw from the same slot. No nodes or scene dependencies.

signal changed(available: int, capacity: int)

var capacity: int = 0
var recharge_time: float = 0.0
var _next_token: int = 0
var _spent: Dictionary[int, float] = {}


func configure(count: int, seconds: float) -> void:
	capacity = maxi(0, count)
	recharge_time = maxf(0.0, seconds)
	_spent.clear()
	changed.emit(available(), capacity)


func available() -> int:
	return capacity - _spent.size()


func spend() -> int:
	if available() <= 0:
		return -1
	_next_token += 1
	_spent[_next_token] = recharge_time
	changed.emit(available(), capacity)
	return _next_token


func is_spent(token: int) -> bool:
	return _spent.has(token)


func remaining(token: int) -> float:
	return _spent.get(token, 0.0)


## Soonest recharge timer among spent items (0.0 when full).
func next_recharge_remaining() -> float:
	if _spent.is_empty():
		return 0.0
	var soonest: float = INF
	for t: float in _spent.values():
		soonest = minf(soonest, t)
	return soonest if is_finite(soonest) else 0.0


## 0..1 progress of the soonest-returning item (1.0 when full).
func next_recharge_progress() -> float:
	if _spent.is_empty() or recharge_time <= 0.0001:
		return 1.0
	return clampf(1.0 - next_recharge_remaining() / recharge_time, 0.0, 1.0)


func return_item(token: int) -> bool:
	if not _spent.erase(token):
		return false
	changed.emit(available(), capacity)
	return true


func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	for token: int in _spent.keys():
		_spent[token] = maxf(0.0, _spent[token] - delta)
		if _spent[token] <= 0.0:
			return_item(token)
