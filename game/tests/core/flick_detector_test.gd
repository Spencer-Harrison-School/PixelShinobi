extends SceneTree
## Unit tests for FlickDetector and the WeaveInput deadzone, using simulated stick samples.
## Plain runner (GUT isn't installed yet; T-001 will port these to GUT):
##   godot --headless --path game -s res://tests/core/flick_detector_test.gd
## Exits with code 1 if any test fails.

const DT := 1.0 / 60.0

var _failures: int = 0
var _count: int = 0


func _init() -> void:
	_test_clean_flick_each_direction()
	_test_held_stick_does_not_repeat()
	_test_slow_drift_below_outer_is_ignored()
	_test_ambiguous_diagonal_is_rejected()
	_test_slightly_off_axis_snaps()
	_test_fast_double_flick()
	_test_require_center_ignores_already_held_stick()
	_test_peak_direction_wins_over_return_path()
	_test_deadzone()
	print("\n%d checks, %d failed" % [_count, _failures])
	quit(1 if _failures > 0 else 0)


# --- Helpers --------------------------------------------------------------------

func _detector() -> FlickDetector:
	var d := FlickDetector.new()
	d.reset(false)
	return d


## Ramps from `from` to `to` over `frames` samples; returns all events produced.
func _ramp(d: FlickDetector, from: Vector2, to: Vector2, frames: int, t: Array) -> Array:
	var events: Array = []
	for i in frames:
		t[0] += DT
		var e: Dictionary = d.feed(from.lerp(to, float(i + 1) / frames), t[0])
		if not e.is_empty():
			events.append(e)
	return events


## A quick out-and-back flick toward `dir` (stick space, Y down).
func _flick(d: FlickDetector, dir: Vector2, t: Array) -> Array:
	var events: Array = _ramp(d, Vector2.ZERO, dir, 3, t)
	events.append_array(_ramp(d, dir, Vector2.ZERO, 3, t))
	return events


func _check(cond: bool, label: String) -> void:
	_count += 1
	if cond:
		print("  ok    ", label)
	else:
		_failures += 1
		print("  FAIL  ", label)


# --- Tests ----------------------------------------------------------------------

func _test_clean_flick_each_direction() -> void:
	print("clean flick in each direction")
	for s in [Sign.UP, Sign.RIGHT, Sign.DOWN, Sign.LEFT]:
		var d := _detector()
		var events: Array = _flick(d, Sign.direction(s), [0.0])
		_check(events.size() == 1 and events[0]["accepted"] and events[0]["sign"] == s,
			"%s -> one accepted %s" % [Sign.name_of(s), Sign.name_of(s)])


func _test_held_stick_does_not_repeat() -> void:
	print("held stick does not repeat")
	var d := _detector()
	var t := [0.0]
	var events: Array = _ramp(d, Vector2.ZERO, Vector2.RIGHT, 3, t)
	events.append_array(_ramp(d, Vector2.RIGHT, Vector2.RIGHT, 60, t)) # hold for a second
	_check(events.is_empty(), "no event while held out")
	events.append_array(_ramp(d, Vector2.RIGHT, Vector2.ZERO, 3, t))
	_check(events.size() == 1 and events[0]["sign"] == Sign.RIGHT, "exactly one event on return")


func _test_slow_drift_below_outer_is_ignored() -> void:
	print("slow drift that never reaches the outer threshold")
	var d := _detector()
	var t := [0.0]
	var events: Array = _ramp(d, Vector2.ZERO, Vector2(0.0, -0.7), 40, t)
	events.append_array(_ramp(d, Vector2(0.0, -0.7), Vector2.ZERO, 40, t))
	_check(events.is_empty(), "no flick")


func _test_ambiguous_diagonal_is_rejected() -> void:
	print("ambiguous diagonal")
	var d := _detector()
	var events: Array = _flick(d, Vector2(1.0, -1.0).normalized(), [0.0])
	_check(events.size() == 1 and not events[0]["accepted"] and events[0]["reason"] == "ambiguous diagonal",
		"45 degrees is rejected with a reason")


func _test_slightly_off_axis_snaps() -> void:
	print("slightly off-axis snaps to the nearest cardinal")
	var d := _detector()
	var a: float = deg_to_rad(20.0) # 20 degrees clockwise from UP
	var events: Array = _flick(d, Vector2(sin(a), -cos(a)), [0.0])
	_check(events.size() == 1 and events[0]["accepted"] and events[0]["sign"] == Sign.UP, "20 degrees -> UP")
	var b: float = deg_to_rad(250.0) # 20 degrees off LEFT
	events = _flick(d, Vector2(sin(b), -cos(b)), [1.0])
	_check(events.size() == 1 and events[0]["accepted"] and events[0]["sign"] == Sign.LEFT, "250 degrees -> LEFT")


func _test_fast_double_flick() -> void:
	print("fast double flick")
	var d := _detector()
	var t := [0.0]
	var events: Array = _flick(d, Sign.direction(Sign.DOWN), t)
	events.append_array(_flick(d, Sign.direction(Sign.DOWN), t))
	_check(events.size() == 2 and events[0]["sign"] == Sign.DOWN and events[1]["sign"] == Sign.DOWN,
		"two DOWN flicks within 0.2 s")


func _test_require_center_ignores_already_held_stick() -> void:
	print("weave started with the stick already pushed")
	var d := FlickDetector.new()
	d.reset(true)
	var t := [0.0]
	var events: Array = _ramp(d, Vector2.UP, Vector2.UP, 10, t) # already held when the weave began
	events.append_array(_ramp(d, Vector2.UP, Vector2.ZERO, 3, t))
	_check(events.is_empty(), "the held push and its release are ignored")
	events.append_array(_flick(d, Sign.direction(Sign.RIGHT), t))
	_check(events.size() == 1 and events[0]["sign"] == Sign.RIGHT, "the next real flick counts")


func _test_peak_direction_wins_over_return_path() -> void:
	print("direction comes from the peak, not the return path")
	var d := _detector()
	var t := [0.0]
	var events: Array = _ramp(d, Vector2.ZERO, Vector2.RIGHT, 3, t)
	# The stick slides off-axis on the way back (a common thumb roll).
	events.append_array(_ramp(d, Vector2.RIGHT, Vector2(0.4, 0.45), 2, t))
	events.append_array(_ramp(d, Vector2(0.4, 0.45), Vector2.ZERO, 2, t))
	_check(events.size() == 1 and events[0]["sign"] == Sign.RIGHT, "still RIGHT")


func _test_deadzone() -> void:
	print("radial deadzone")
	_check(WeaveInput.apply_deadzone(Vector2(0.1, 0.0), 0.15) == Vector2.ZERO, "inside the deadzone -> zero")
	_check(is_equal_approx(WeaveInput.apply_deadzone(Vector2(1.0, 0.0), 0.15).length(), 1.0), "full push -> 1")
	var mid: float = WeaveInput.apply_deadzone(Vector2(0.575, 0.0), 0.15).length()
	_check(is_equal_approx(mid, 0.5), "halfway past the deadzone -> 0.5 (got %.3f)" % mid)
