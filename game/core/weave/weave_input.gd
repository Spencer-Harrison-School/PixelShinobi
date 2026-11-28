class_name WeaveInput
extends Node
## Reads the controller (or keyboard) and turns hand signs into weaves.
## See docs/design/01-combat-and-magic.md §1 and §5.
##
## - Hold RT: weave with the right stick. Aim locks while weaving.
## - Hold LT + RT: twin weave with both sticks. LT alone does nothing.
## - Release RT: emits weave_released(result). Dash cancels the weave.
## Signs are free here; chakra is charged when the result is cast (elsewhere).

signal sign_added(hand: int, sign: int)
## Every flick, accepted or rejected (used by the Weave Lab log).
signal flick_detected(hand: int, event: Dictionary)
signal flick_rejected(hand: int, event: Dictionary)
signal weave_started(mode: int)
signal weave_released(result: WeaveResult)
signal weave_cancelled
signal device_changed(device_name: String, connected: bool)

enum Hand { RIGHT, LEFT }
enum State { IDLE, WEAVING, TWIN }

@export_range(0.0, 0.5, 0.01) var left_deadzone: float = 0.15
@export_range(0.0, 0.5, 0.01) var right_deadzone: float = 0.15
## Thresholds are measured on the deadzone-processed stick (0..1).
@export_range(0.05, 0.9, 0.01) var inner_threshold: float = 0.3
@export_range(0.1, 1.0, 0.01) var outer_threshold: float = 0.8
@export_range(5.0, 45.0, 0.5) var snap_tolerance_deg: float = 30.0
@export_range(0.05, 0.95, 0.01) var trigger_press: float = 0.5
@export var max_signs_per_hand: int = 6

var state: State = State.IDLE
var device: int = -1
var device_name: String = ""

# Latest samples, read-only for other nodes (debug views, movement).
var raw_left: Vector2 = Vector2.ZERO
var raw_right: Vector2 = Vector2.ZERO
var left_stick: Vector2 = Vector2.ZERO
var right_stick: Vector2 = Vector2.ZERO
var lt: float = 0.0
var rt: float = 0.0
## Aim direction in stick space (Y down). Locked while weaving.
var aim: Vector2 = Vector2.UP

var _signs: Dictionary = {}
var _detectors: Dictionary = {}
var _time: float = 0.0


func _init() -> void:
	var right: Array[int] = []
	var left: Array[int] = []
	_signs = {Hand.RIGHT: right, Hand.LEFT: left}
	_detectors = {Hand.RIGHT: FlickDetector.new(), Hand.LEFT: FlickDetector.new()}


func _ready() -> void:
	GameInput.ensure_actions()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_pick_device()


func is_weaving() -> bool:
	return state != State.IDLE


func signs_for(hand: int) -> Array[int]:
	return _signs[hand]


## Radial deadzone with rescale, so output magnitude runs 0..1 from the deadzone edge.
static func apply_deadzone(v: Vector2, deadzone: float) -> Vector2:
	var m: float = v.length()
	if m <= deadzone:
		return Vector2.ZERO
	return v / m * minf(1.0, (m - deadzone) / (1.0 - deadzone))


var input_locked: bool = false


func set_input_locked(value: bool) -> void:
	input_locked = value
	if value and state != State.IDLE:
		_cancel()


func _physics_process(delta: float) -> void:
	if input_locked:
		return
	_time += delta
	_sync_detectors()
	_read_inputs()
	if state == State.IDLE and right_stick.length() > 0.5:
		aim = right_stick.normalized()
	_step()


func _sync_detectors() -> void:
	for d: FlickDetector in _detectors.values():
		d.inner_threshold = inner_threshold
		d.outer_threshold = outer_threshold
		d.snap_tolerance_deg = snap_tolerance_deg


func _read_inputs() -> void:
	if device >= 0:
		raw_left = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		raw_right = Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		lt = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT)
		rt = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT)
	else:
		raw_left = Vector2.ZERO
		raw_right = Vector2.ZERO
		lt = 0.0
		rt = 0.0
	# Keyboard stand-ins override when held.
	var kb_right := _key_vector(GameInput.SIGN_UP, GameInput.SIGN_RIGHT, GameInput.SIGN_DOWN, GameInput.SIGN_LEFT)
	var kb_left := _key_vector(GameInput.LSIGN_UP, GameInput.LSIGN_RIGHT, GameInput.LSIGN_DOWN, GameInput.LSIGN_LEFT)
	if kb_right != Vector2.ZERO:
		raw_right = kb_right
	if kb_left != Vector2.ZERO:
		raw_left = kb_left
	if Input.is_action_pressed(GameInput.WEAVE_KEY):
		rt = 1.0
	if Input.is_action_pressed(GameInput.TWIN_KEY):
		lt = 1.0
	left_stick = apply_deadzone(raw_left, left_deadzone)
	right_stick = apply_deadzone(raw_right, right_deadzone)


func _key_vector(up: StringName, right: StringName, down: StringName, left: StringName) -> Vector2:
	var v := Vector2(
		Input.get_action_strength(right) - Input.get_action_strength(left),
		Input.get_action_strength(down) - Input.get_action_strength(up))
	return v.normalized() if v != Vector2.ZERO else v


func _step() -> void:
	var rt_down: bool = rt >= trigger_press
	var lt_down: bool = lt >= trigger_press
	match state:
		State.IDLE:
			if rt_down:
				_begin(State.TWIN if lt_down else State.WEAVING)
		State.WEAVING, State.TWIN:
			if Input.is_action_just_pressed(GameInput.DASH):
				_cancel()
				return
			if state == State.WEAVING and lt_down:
				state = State.TWIN
				(_detectors[Hand.LEFT] as FlickDetector).reset(true)
				weave_started.emit(WeaveResult.Mode.TWIN)
			_feed(Hand.RIGHT, right_stick)
			if state == State.TWIN:
				_feed(Hand.LEFT, left_stick)
			if not rt_down:
				_release()


func _begin(new_state: State) -> void:
	state = new_state
	for hand: int in _signs:
		(_signs[hand] as Array[int]).clear()
	for d: FlickDetector in _detectors.values():
		d.reset(true)
	weave_started.emit(WeaveResult.Mode.TWIN if new_state == State.TWIN else WeaveResult.Mode.SINGLE)


func _feed(hand: int, v: Vector2) -> void:
	var event: Dictionary = (_detectors[hand] as FlickDetector).feed(v, _time)
	if event.is_empty():
		return
	event["hand"] = hand
	event["time"] = _time
	var signs: Array[int] = _signs[hand]
	if event["accepted"] and signs.size() >= max_signs_per_hand:
		event["accepted"] = false
		event["reason"] = "max signs reached"
	flick_detected.emit(hand, event)
	if not event["accepted"]:
		flick_rejected.emit(hand, event)
		return
	signs.append(event["sign"])
	sign_added.emit(hand, event["sign"])


func _release() -> void:
	var result := WeaveResult.new()
	result.mode = WeaveResult.Mode.TWIN if state == State.TWIN else WeaveResult.Mode.SINGLE
	result.right = (_signs[Hand.RIGHT] as Array[int]).duplicate()
	result.left = (_signs[Hand.LEFT] as Array[int]).duplicate()
	state = State.IDLE
	weave_released.emit(result)


func _cancel() -> void:
	state = State.IDLE
	for hand: int in _signs:
		(_signs[hand] as Array[int]).clear()
	weave_cancelled.emit()


func _pick_device() -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	device = pads[0] if pads.size() > 0 else -1
	device_name = Input.get_joy_name(device) if device >= 0 else ""
	device_changed.emit(device_name, device >= 0)


func _on_joy_connection_changed(id: int, connected: bool) -> void:
	var lost_active: bool = not connected and id == device
	if lost_active and state != State.IDLE:
		_cancel()
	if lost_active or (connected and device < 0):
		_pick_device()
