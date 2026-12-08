class_name GameInput
extends RefCounted
## Code-defined input actions for buttons and keys. They're registered at runtime, so the input
## map lives in one reviewable place instead of serialized project settings.
## Analog sticks and triggers are not actions: WeaveInput (and later movement) read the joypad
## axes directly, so they get raw values and custom deadzones.

const DASH := &"dash"
const JUMP := &"jump"
const LIGHT := &"light"
const TOOL_LINK := &"tool_link"
const TOOL_THROW := &"tool_throw"
const WIRE := &"wire"
## Static-button equipped jutsu slots (T-072: 2 active slots on LB/RB and Q/1, E/2).
const JUTSU_1 := &"jutsu_1"
const JUTSU_2 := &"jutsu_2"
## Keyboard stand-ins for the triggers: Shift = RT (weave), Ctrl = LT (wire).
const WEAVE_KEY := &"weave_key"
## Keyboard stand-ins for the right stick (arrows) and the left stick (IJKL) while weaving.
const SIGN_UP := &"sign_up"
const SIGN_RIGHT := &"sign_right"
const SIGN_DOWN := &"sign_down"
const SIGN_LEFT := &"sign_left"
const LSIGN_UP := &"lsign_up"
const LSIGN_RIGHT := &"lsign_right"
const LSIGN_DOWN := &"lsign_down"
const LSIGN_LEFT := &"lsign_left"


## Safe to call repeatedly; existing actions are left untouched.
static func ensure_actions() -> void:
	_add(JUMP, [_joy(JOY_BUTTON_LEFT_STICK), _key(KEY_C)])
	_add(DASH, [_joy(JOY_BUTTON_A), _key(KEY_SPACE)])
	_add(LIGHT, [_joy(JOY_BUTTON_X), _mouse(MOUSE_BUTTON_LEFT)])
	_add(TOOL_LINK, [_joy(JOY_BUTTON_Y), _mouse(MOUSE_BUTTON_RIGHT)])
	_add(TOOL_THROW, [_joy(JOY_BUTTON_B), _key(KEY_F)])
	var wire_axis := InputEventJoypadMotion.new()
	wire_axis.device = -1
	wire_axis.axis = JOY_AXIS_TRIGGER_LEFT
	wire_axis.axis_value = 1.0
	_add(WIRE, [wire_axis, _key(KEY_CTRL)])
	_add(JUTSU_1, [_joy(JOY_BUTTON_LEFT_SHOULDER), _key(KEY_Q), _key(KEY_1)])
	_add(JUTSU_2, [_joy(JOY_BUTTON_RIGHT_SHOULDER), _key(KEY_E), _key(KEY_2)])
	_add(WEAVE_KEY, [_key(KEY_SHIFT)])
	_add(SIGN_UP, [_key(KEY_UP)])
	_add(SIGN_RIGHT, [_key(KEY_RIGHT)])
	_add(SIGN_DOWN, [_key(KEY_DOWN)])
	_add(SIGN_LEFT, [_key(KEY_LEFT)])
	_add(LSIGN_UP, [_key(KEY_I)])
	_add(LSIGN_RIGHT, [_key(KEY_L)])
	_add(LSIGN_DOWN, [_key(KEY_K)])
	_add(LSIGN_LEFT, [_key(KEY_J)])


static func _add(action: StringName, events: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for e: InputEvent in events:
		InputMap.action_add_event(action, e)


static func _joy(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1 # any controller
	e.button_index = button
	return e


static func _key(key: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = key
	return e


static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e
