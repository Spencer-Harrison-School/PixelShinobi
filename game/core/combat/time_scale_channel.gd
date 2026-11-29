class_name TimeScaleChannel
extends RefCounted
## Named requests use the slowest rate. Timed requests age in caller time.

class Request:
	var rate: float = 1.0
	var curve: Curve
	var duration: float = 0.0
	var elapsed: float = 0.0

var _requests: Dictionary[StringName, Request] = {}


func set_rate(id: StringName, rate: float) -> void:
	var entry := Request.new()
	entry.rate = clampf(rate, 0.0, 1.0)
	_requests[id] = entry


func play(id: StringName, duration: float, curve: Curve) -> void:
	if duration <= 0.0 or curve == null:
		return
	var entry := Request.new()
	entry.duration = duration
	entry.curve = curve
	_requests[id] = entry


func clear(id: StringName) -> void:
	_requests.erase(id)


func has_request(id: StringName) -> bool:
	return _requests.has(id)


func held_rate(id: StringName) -> float:
	var entry: Request = _requests.get(id)
	return entry.rate if entry != null and entry.curve == null else 1.0


## Split at request boundaries so the slowest active rate applies to each
## part of a step, even if a request expires before the step ends.
func advance(delta: float, maximum_rate: float = 1.0) -> float:
	if delta <= 0.0 or _requests.is_empty():
		return maximum_rate
	var remaining: float = delta
	var elapsed_at_local_rate: float = 0.0
	while remaining > 0.0:
		var span: float = remaining
		for entry: Request in _requests.values():
			if entry.curve != null:
				span = minf(span, entry.duration - entry.elapsed)
		var rate: float = maximum_rate
		for id: StringName in _requests.keys():
			var entry: Request = _requests[id]
			if entry.curve == null:
				rate = minf(rate, entry.rate)
			else:
				var midpoint: float = (entry.elapsed + span * 0.5) / entry.duration
				rate = minf(rate, clampf(entry.curve.sample_baked(midpoint), 0.0, 1.0))
				if span >= entry.duration - entry.elapsed:
					_requests.erase(id)
				else:
					entry.elapsed += span
		elapsed_at_local_rate += span * rate
		remaining -= span
	return elapsed_at_local_rate / delta
