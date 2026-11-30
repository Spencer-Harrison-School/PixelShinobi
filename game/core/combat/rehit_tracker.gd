class_name RehitTracker
extends RefCounted
## The re-hit interval for one attack instance (docs/tech/combat-model.md §2): how soon the
## same attack may damage the same target again. Pure: the owner advances it with its own
## clock. An interval of INF means "once per attack" (a strike or a throw).

var interval: float = INF
var _time: float = 0.0
var _last_hit: Dictionary[int, float] = {}


func _init(p_interval: float = INF) -> void:
	interval = p_interval


func advance(delta: float) -> void:
	if is_finite(delta) and delta > 0.0:
		_time += delta


## Returns true and records the hit if `target_id` may be hit now.
func try_hit(target_id: int) -> bool:
	if _last_hit.has(target_id):
		if not is_finite(interval) or _time - _last_hit[target_id] < interval:
			return false
	_last_hit[target_id] = _time
	return true


func has_hit(target_id: int) -> bool:
	return _last_hit.has(target_id)


func has_hit_any() -> bool:
	return not _last_hit.is_empty()


func reset() -> void:
	_last_hit.clear()
	_time = 0.0
