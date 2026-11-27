class_name FlickDetector
extends RefCounted
## Turns a stream of deadzone-processed stick vectors into discrete flicks.
## Pure logic: no Input reads, so it can be unit-tested with simulated samples.
##
## A flick is a push past `outer_threshold` followed by a return below `inner_threshold`.
## Its direction comes from the peak sample while the stick was out, snapped to the nearest
## cardinal. If the peak is further than `snap_tolerance_deg` from every cardinal, the flick
## is rejected as an ambiguous diagonal.

enum State { WAIT_CENTER, ARMED, OUT }

var inner_threshold: float = 0.3
var outer_threshold: float = 0.8
var snap_tolerance_deg: float = 30.0

var _state: State = State.WAIT_CENTER
var _peak: Vector2 = Vector2.ZERO
var _out_time: float = 0.0


## require_center: ignore a stick that's already pushed out until it returns to center first.
func reset(require_center: bool = true) -> void:
	_state = State.WAIT_CENTER if require_center else State.ARMED
	_peak = Vector2.ZERO


func is_out() -> bool:
	return _state == State.OUT


func is_armed() -> bool:
	return _state == State.ARMED


## Feed one sample. Returns an empty Dictionary, or a flick event:
## { sign, angle, deviation, peak, duration, accepted, reason }
func feed(v: Vector2, time: float) -> Dictionary:
	var m: float = v.length()
	match _state:
		State.WAIT_CENTER:
			if m <= inner_threshold:
				_state = State.ARMED
		State.ARMED:
			if m >= outer_threshold:
				_state = State.OUT
				_peak = v
				_out_time = time
		State.OUT:
			if m > _peak.length():
				_peak = v
			if m <= inner_threshold:
				_state = State.ARMED
				return _classify(time)
	return {}


func _classify(time: float) -> Dictionary:
	# Degrees clockwise from UP; stick Y is down-positive.
	var angle: float = fposmod(rad_to_deg(atan2(_peak.x, -_peak.y)), 360.0)
	var index: int = int(round(angle / 90.0)) % 4
	var deviation: float = absf(fposmod(angle - index * 90.0 + 180.0, 360.0) - 180.0)
	var event := {
		"sign": index,
		"angle": angle,
		"deviation": deviation,
		"peak": _peak.length(),
		"duration": time - _out_time,
		"accepted": true,
		"reason": "",
	}
	if deviation > snap_tolerance_deg:
		event["accepted"] = false
		event["reason"] = "ambiguous diagonal"
	return event
