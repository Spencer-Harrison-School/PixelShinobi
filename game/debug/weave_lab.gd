extends Control
## Weave Lab: a debug scene for controller support and sign weaving (T-004).
##   godot --path game res://debug/weave_lab.tscn
## Shows both sticks with their threshold rings, the triggers, buttons, the signs being woven,
## a flick log, and CAST/FIZZLE against a small test recipe list. Sliders tune the WeaveInput
## live; "Copy values" puts the tuned numbers on the clipboard; "Record" writes a CSV to user://.

## Test recipes. These match the milestone-1 design until JutsuMatcher (T-003) replaces this.
const RECIPES: Array[Dictionary] = [
	{"name": "Bullet", "twin": false, "right": [Sign.UP, Sign.RIGHT], "left": []},
	{"name": "Wall", "twin": false, "right": [Sign.DOWN, Sign.DOWN, Sign.LEFT], "left": []},
	{"name": "Eruption (forbidden)", "twin": true, "right": [Sign.UP, Sign.UP], "left": [Sign.DOWN, Sign.DOWN]},
]

const OK_HEX := "9fe870"
const BAD_HEX := "ff7a7a"
const DIM_HEX := "7a8199"
const INFO_HEX := "8fc7ff"

var _weave: WeaveInput
var _left_view: StickView
var _right_view: StickView
var _lt_bar: TriggerBar
var _rt_bar: TriggerBar
var _trail: SignTrail
var _status: Label
var _result: Label
var _log: RichTextLabel
var _log_lines: PackedStringArray = []
var _record_toggle: CheckButton
var _record_label: Label
var _csv: FileAccess
var _value_labels: Dictionary = {}


func _ready() -> void:
	_weave = WeaveInput.new()
	_weave.name = "WeaveInput"
	_weave.process_physics_priority = -10 # update before this scene samples it
	add_child(_weave)
	_build_ui()
	_weave.flick_detected.connect(_on_flick)
	_weave.weave_started.connect(_on_weave_started)
	_weave.weave_released.connect(_on_weave_released)
	_weave.weave_cancelled.connect(_on_weave_cancelled)
	_weave.device_changed.connect(_on_device_changed)
	_on_device_changed(_weave.device_name, _weave.device >= 0)


func _physics_process(_delta: float) -> void:
	var weaving: bool = _weave.is_weaving()
	var twin: bool = _weave.state == WeaveInput.State.TWIN
	_left_view.push_sample(_weave.raw_left)
	_right_view.push_sample(_weave.raw_right)
	for v: StickView in [_left_view, _right_view]:
		v.inner = _weave.inner_threshold
		v.outer = _weave.outer_threshold
		v.tolerance_deg = _weave.snap_tolerance_deg
	_left_view.deadzone = _weave.left_deadzone
	_right_view.deadzone = _weave.right_deadzone
	_left_view.active = twin
	_right_view.active = weaving
	_lt_bar.value = _weave.lt
	_rt_bar.value = _weave.rt
	_lt_bar.threshold = _weave.trigger_press
	_rt_bar.threshold = _weave.trigger_press
	_trail.weaving = weaving
	_trail.twin = twin
	if weaving:
		_trail.right = _weave.signs_for(WeaveInput.Hand.RIGHT).duplicate()
		_trail.left = _weave.signs_for(WeaveInput.Hand.LEFT).duplicate()
	_status.text = _status_text()
	if _csv != null:
		_csv.store_line("%.4f,%.4f,%.4f,%.4f,%.4f,%.3f,%.3f,%s," % [
			Time.get_ticks_msec() / 1000.0, _weave.raw_left.x, _weave.raw_left.y,
			_weave.raw_right.x, _weave.raw_right.y, _weave.lt, _weave.rt, WeaveInput.State.keys()[_weave.state]])


# --- WeaveInput events -------------------------------------------------------------------

func _on_flick(hand: int, e: Dictionary) -> void:
	(_left_view if hand == WeaveInput.Hand.LEFT else _right_view).flash(e)
	var hand_tag: String = "L" if hand == WeaveInput.Hand.LEFT else "R"
	var line: String = "%7.2fs  %s  %-5s  peak %.2f  angle %5.1f°  off-axis %4.1f°  %.2fs" % [
		e["time"], hand_tag, Sign.name_of(e["sign"]), e["peak"], e["angle"], e["deviation"], e["duration"]]
	if e["accepted"]:
		_log_line(line, OK_HEX)
	else:
		_log_line(line + "   REJECTED (%s)" % e["reason"], DIM_HEX)
	_csv_event("flick %s %s %s" % [hand_tag, Sign.name_of(e["sign"]), "ok" if e["accepted"] else e["reason"]])


func _on_weave_started(mode: int) -> void:
	_trail.right.clear()
	_trail.left.clear()
	_result.text = "weaving…" if mode == WeaveResult.Mode.SINGLE else "TWIN weaving…"
	_result.modulate = Color.WHITE
	_log_line("— weave started (%s)" % ("twin" if mode == WeaveResult.Mode.TWIN else "single"), INFO_HEX)


func _on_weave_released(result: WeaveResult) -> void:
	_trail.right = result.right.duplicate()
	_trail.left = result.left.duplicate()
	var outcome: String
	if result.is_empty():
		outcome = "EMPTY (nothing woven)"
		_result.modulate = Color(0.6, 0.62, 0.7)
	else:
		var jutsu: String = _match(result)
		if jutsu != "":
			outcome = "CAST  %s" % jutsu
			_result.modulate = Color(OK_HEX)
		else:
			outcome = "FIZZLE"
			_result.modulate = Color(BAD_HEX)
	_result.text = "%s\n%s" % [outcome, result.describe()]
	_log_line("— released: %s   %s" % [outcome, result.describe()], OK_HEX if outcome.begins_with("CAST") else BAD_HEX)
	_csv_event("release %s %s" % [outcome, result.describe()])


func _on_weave_cancelled() -> void:
	_trail.right.clear()
	_trail.left.clear()
	_result.text = "CANCELLED (dash)"
	_result.modulate = Color(INFO_HEX)
	_log_line("— weave cancelled by dash", INFO_HEX)
	_csv_event("cancel")


func _on_device_changed(device_name: String, connected: bool) -> void:
	if connected:
		_log_line("controller connected: %s (#%d)" % [device_name, _weave.device], INFO_HEX)
	else:
		_log_line("no controller: using keyboard (Shift + arrows; Ctrl + Shift twin with IJKL; Space cancels)", DIM_HEX)


func _match(result: WeaveResult) -> String:
	var twin: bool = result.mode == WeaveResult.Mode.TWIN
	for recipe: Dictionary in RECIPES:
		if recipe["twin"] != twin:
			continue
		if _same(result.right, recipe["right"]) and (not twin or _same(result.left, recipe["left"])):
			return recipe["name"]
	return ""


func _same(a: Array[int], b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != int(b[i]):
			return false
	return true


func _status_text() -> String:
	var lines: PackedStringArray = []
	if _weave.device >= 0:
		lines.append("Controller: %s  (#%d)" % [_weave.device_name, _weave.device])
	else:
		lines.append("Controller: none, using keyboard")
	lines.append("State: %s" % WeaveInput.State.keys()[_weave.state])
	lines.append("Buttons:  A dash %s   X light %s   Y heavy %s" % [
		_on(GameInput.DASH), _on(GameInput.LIGHT), _on(GameInput.HEAVY)])
	lines.append("Aim: (%.2f, %.2f)%s" % [_weave.aim.x, _weave.aim.y, "  LOCKED" if _weave.is_weaving() else ""])
	return "\n".join(lines)


func _on(action: StringName) -> String:
	return "[ON]" if Input.is_action_pressed(action) else "[  ]"


# --- Logging and recording -------------------------------------------------------------------

func _log_line(text: String, hex: String) -> void:
	_log_lines.append("[color=#%s]%s[/color]" % [hex, text])
	if _log_lines.size() > 300:
		_log_lines = _log_lines.slice(_log_lines.size() - 300)
	_log.text = "\n".join(_log_lines)
	_log.scroll_to_line(_log.get_line_count())


func _csv_event(text: String) -> void:
	if _csv != null:
		_csv.store_line("%.4f,,,,,,,,%s" % [Time.get_ticks_msec() / 1000.0, text.replace(",", ";")])


func _on_record_toggled(on: bool) -> void:
	if on:
		var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
		var path: String = "user://weave_session_%s.csv" % stamp
		_csv = FileAccess.open(path, FileAccess.WRITE)
		if _csv == null:
			_record_label.text = "could not open %s" % path
			_record_toggle.set_pressed_no_signal(false)
			return
		_csv.store_line("t,raw_lx,raw_ly,raw_rx,raw_ry,lt,rt,state,event")
		_record_label.text = "recording to " + ProjectSettings.globalize_path(path)
		_log_line("recording → " + ProjectSettings.globalize_path(path), INFO_HEX)
	else:
		if _csv != null:
			_csv.close()
			_csv = null
		_record_label.text = "not recording"


func _on_copy_values() -> void:
	var text: String = "left_deadzone = %.2f\nright_deadzone = %.2f\ninner_threshold = %.2f\nouter_threshold = %.2f\nsnap_tolerance_deg = %.1f\ntrigger_press = %.2f" % [
		_weave.left_deadzone, _weave.right_deadzone, _weave.inner_threshold, _weave.outer_threshold,
		_weave.snap_tolerance_deg, _weave.trigger_press]
	DisplayServer.clipboard_set(text)
	print("Weave Lab tuned values:\n" + text)
	_log_line("copied values: " + text.replace("\n", ", "), INFO_HEX)


# --- UI construction ---------------------------------------------------------------------------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0b0d14")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var title := Label.new()
	title.text = "WEAVE LAB  ·  hold RT and flick the right stick · LT + RT twin weave · A cancels · release RT to cast"
	title.add_theme_font_size_override("font_size", 20)
	root.add_child(title)
	var recipes := Label.new()
	recipes.text = "Test recipes:  Bullet = UP RIGHT    Wall = DOWN DOWN LEFT    Eruption (twin) = L: DOWN DOWN + R: UP UP"
	recipes.modulate = Color(INFO_HEX)
	root.add_child(recipes)

	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)

	var left_col := VBoxContainer.new()
	_left_view = _make_stick("LEFT STICK (twin hand)")
	left_col.add_child(_left_view)
	_lt_bar = _make_trigger("LT")
	left_col.add_child(_lt_bar)
	top.add_child(left_col)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 10)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 17)
	mid.add_child(_status)
	_trail = SignTrail.new()
	_trail.custom_minimum_size = Vector2(0, 170)
	mid.add_child(_trail)
	_result = Label.new()
	_result.add_theme_font_size_override("font_size", 30)
	_result.text = "waiting for a weave"
	mid.add_child(_result)
	top.add_child(mid)

	var right_col := VBoxContainer.new()
	_right_view = _make_stick("RIGHT STICK (sign hand)")
	right_col.add_child(_right_view)
	_rt_bar = _make_trigger("RT")
	right_col.add_child(_rt_bar)
	top.add_child(right_col)

	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 280)
	bottom.add_theme_constant_override("separation", 16)
	root.add_child(bottom)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_override("normal_font", _mono_font())
	_log.add_theme_font_size_override("normal_font_size", 14)
	bottom.add_child(_log)

	var tune := VBoxContainer.new()
	tune.custom_minimum_size = Vector2(460, 0)
	var grid := GridContainer.new()
	grid.columns = 3
	_add_slider(grid, "Left deadzone", "left_deadzone", 0.0, 0.5, 0.01)
	_add_slider(grid, "Right deadzone", "right_deadzone", 0.0, 0.5, 0.01)
	_add_slider(grid, "Inner threshold", "inner_threshold", 0.05, 0.9, 0.01)
	_add_slider(grid, "Outer threshold", "outer_threshold", 0.1, 1.0, 0.01)
	_add_slider(grid, "Snap tolerance °", "snap_tolerance_deg", 5.0, 45.0, 0.5)
	_add_slider(grid, "Trigger press", "trigger_press", 0.05, 0.95, 0.01)
	tune.add_child(grid)
	var copy := Button.new()
	copy.text = "Copy values"
	copy.pressed.connect(_on_copy_values)
	tune.add_child(copy)
	_record_toggle = CheckButton.new()
	_record_toggle.text = "Record session (CSV)"
	_record_toggle.toggled.connect(_on_record_toggled)
	tune.add_child(_record_toggle)
	_record_label = Label.new()
	_record_label.text = "not recording"
	_record_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_record_label.modulate = Color(DIM_HEX)
	tune.add_child(_record_label)
	bottom.add_child(tune)


func _make_stick(label: String) -> StickView:
	var v := StickView.new()
	v.title = label
	v.custom_minimum_size = Vector2(330, 330)
	return v


func _make_trigger(label: String) -> TriggerBar:
	var b := TriggerBar.new()
	b.title = label
	b.custom_minimum_size = Vector2(330, 34)
	return b


func _add_slider(grid: GridContainer, label: String, prop: String, lo: float, hi: float, step: float) -> void:
	var name_label := Label.new()
	name_label.text = label
	grid.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = _weave.get(prop)
	slider.custom_minimum_size = Vector2(220, 0)
	slider.focus_mode = Control.FOCUS_NONE # keep sticks/arrows from driving the sliders
	grid.add_child(slider)
	var value_label := Label.new()
	value_label.text = "%.2f" % slider.value
	value_label.custom_minimum_size = Vector2(56, 0)
	grid.add_child(value_label)
	_value_labels[prop] = value_label
	slider.value_changed.connect(func(v: float) -> void:
		_weave.set(prop, v)
		value_label.text = "%.2f" % v)


func _mono_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Courier New", "monospace"])
	return f
