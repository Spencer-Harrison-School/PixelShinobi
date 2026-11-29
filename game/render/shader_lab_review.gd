class_name ShaderLabReview
extends Node
## Animation review mode for the shader lab (T-040). Pick any clip, play it at any speed, step
## frame by frame or scrub, show onion-skin ghosts of nearby frames, and pin notes to frames.
## Notes are saved by AnimationNoteBook to docs/animation_notes/<clip>.md for the agent to read.
##
## Keys while active: Space play/pause, Left/Right step a frame, O onion skins, M the captured
## skeleton over mocap clips (T-045: MocapReferenceOverlay).

signal activated_changed(active: bool)

const FPS: float = 60.0
const SPEEDS: Array[float] = [0.1, 0.25, 0.5, 1.0]
## Ghost tints; the alpha fades with each step further from the current frame.
const GHOST_PAST := Color(0.35, 0.65, 1.0, 0.1)
const GHOST_FUTURE := Color(1.0, 0.6, 0.3, 0.1)

## Ghosts on each side of the current frame, and how many frames apart they are.
@export_range(1, 4) var onion_count: int = 1
@export_range(1, 12) var onion_step_frames: int = 6

var active: bool = false
var clip: StringName = &""
var time: float = 0.0
var playing: bool = false
var speed: float = 0.25
var onion_enabled: bool = true
var mocap_enabled: bool = true
var mocap_overlay: MocapReferenceOverlay
var notes: Array[Dictionary] = []
var note_book: AnimationNoteBook = AnimationNoteBook.new()

var _player: AnimationPlayer
var _model_scene: PackedScene
var _ghost_parent: Node3D
var _ghosts: Array[Node3D] = []
var _ghost_players: Array[AnimationPlayer] = []
var _ghost_offsets: Array[int] = []
var _saved_speed_scale: float = 1.0

var _panel: PanelContainer
var _clip_option: OptionButton
var _frame_label: Label
var _play_button: Button
var _scrub: HSlider
var _speed_option: OptionButton
var _onion_check: CheckBox
var _mocap_check: CheckBox
var _mocap_label: Label
var _note_edit: LineEdit
var _note_list: ItemList
var _syncing: bool = false


## `player` drives the reviewed model; `model_scene` is instanced for the ghosts under
## `ghost_parent` (the model's turntable); the panel goes into `ui_root`.
func setup(player: AnimationPlayer, model_scene: PackedScene, ghost_parent: Node3D, ui_root: Control) -> void:
	_player = player
	_model_scene = model_scene
	_ghost_parent = ghost_parent
	mocap_overlay = MocapReferenceOverlay.new()
	mocap_overlay.visible = false
	if ghost_parent != null:
		ghost_parent.add_child(mocap_overlay)
	if player != null:
		var root: Node = player.get_node_or_null(player.root_node)
		var found: Array[Node] = root.find_children("*", "Skeleton3D", true, false) if root != null else []
		if not found.is_empty():
			mocap_overlay.model_skeleton = found[0] as Skeleton3D
	if ui_root != null:
		_build_panel(ui_root)


func set_active(value: bool) -> void:
	if value == active or _player == null:
		return
	active = value
	if active:
		_saved_speed_scale = _player.speed_scale
		_player.speed_scale = 0.0
		_refresh_clip_list()
		select_clip(clip if _player.has_animation(clip) else StringName(_player.current_animation))
	else:
		playing = false
		_player.speed_scale = _saved_speed_scale
		_set_ghosts_visible(false)
		mocap_overlay.visible = false
	if _panel != null:
		_panel.visible = active
	activated_changed.emit(active)


func select_clip(clip_name: StringName) -> void:
	if _player == null or not _player.has_animation(clip_name):
		var list: PackedStringArray = _clip_names()
		if list.is_empty():
			return
		clip_name = StringName(list[0])
	clip = clip_name
	time = 0.0
	_player.play(clip, 0.0)
	_player.speed_scale = 0.0
	if _ghosts.is_empty():
		_build_ghosts()
	for gp: AnimationPlayer in _ghost_players:
		gp.play(clip, 0.0)
		gp.speed_scale = 0.0
	mocap_overlay.load_clip(clip)
	if _mocap_check != null:
		_mocap_check.disabled = not mocap_overlay.has_data()
	notes = note_book.load_notes(clip)
	if _clip_option != null:
		var list: PackedStringArray = _clip_names()
		_clip_option.select(maxi(0, list.find(String(clip))))
	_refresh_notes()
	if _scrub != null:
		_scrub.max_value = frame_count()
	apply_pose()


func clip_length() -> float:
	if _player == null or not _player.has_animation(clip):
		return 0.0
	return _player.get_animation(clip).length


func frame_count() -> int:
	return roundi(clip_length() * FPS)


func current_frame() -> int:
	return roundi(time * FPS)


func set_frame(frame: int) -> void:
	time = clampi(frame, 0, frame_count()) / FPS
	apply_pose()


func step(frames: int) -> void:
	playing = false
	var count: int = maxi(1, frame_count())
	set_frame(posmod(current_frame() + frames, count + 1))


func toggle_play() -> void:
	playing = not playing
	if playing and current_frame() >= frame_count():
		time = 0.0
	_update_labels()


## Shows or hides the captured skeleton (only mocap clips have one).
func set_mocap(enabled: bool) -> void:
	mocap_enabled = enabled
	if _mocap_check != null and _mocap_check.button_pressed != enabled:
		_mocap_check.button_pressed = enabled
	apply_pose()


func set_onion(enabled: bool) -> void:
	onion_enabled = enabled
	if _onion_check != null and _onion_check.button_pressed != enabled:
		_onion_check.button_pressed = enabled
	apply_pose()


func add_note(text: String) -> void:
	if clip == &"" or text.strip_edges().is_empty():
		return
	notes = note_book.add_note(clip, current_frame(), text)
	_refresh_notes()


func remove_note(index: int) -> void:
	notes = note_book.remove_note(clip, index)
	_refresh_notes()


func _process(delta: float) -> void:
	if not active or _player == null:
		return
	if playing:
		var length: float = clip_length()
		time += delta * speed
		if length > 0.0 and time > length:
			time = fmod(time, length)
		apply_pose()


## Shows the reviewed model and the ghosts at the current time.
func apply_pose() -> void:
	if _player == null or not _player.has_animation(clip):
		return
	if StringName(_player.current_animation) != clip:
		_player.play(clip, 0.0)
	_player.speed_scale = 0.0
	_player.seek(time, true)
	var length: float = clip_length()
	for i: int in _ghosts.size():
		var t: float = time + _ghost_offsets[i] / FPS
		var shown: bool = active and onion_enabled and t >= 0.0 and t <= length
		_ghosts[i].visible = shown
		if shown:
			_ghost_players[i].seek(t, true)
	mocap_overlay.visible = active and mocap_enabled and mocap_overlay.has_data()
	mocap_overlay.show_frame(current_frame())
	_update_labels()


func _unhandled_input(event: InputEvent) -> void:
	if not active or not event is InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed:
		return
	match key.keycode:
		KEY_LEFT:
			step(-1)
		KEY_RIGHT:
			step(1)
		KEY_SPACE:
			if key.echo:
				return
			toggle_play()
		KEY_O:
			if key.echo:
				return
			set_onion(not onion_enabled)
		KEY_M:
			if key.echo:
				return
			set_mocap(not mocap_enabled)
		_:
			return
	get_viewport().set_input_as_handled()


## The catalog's clips in its order (base, then each style), then the review-only mocap clips.
func _clip_names() -> PackedStringArray:
	var names := PackedStringArray()
	if _player == null:
		return names
	for clip: StringName in AnimationCatalog.all_clips():
		if _player.has_animation(clip):
			names.append(String(clip))
	var review := PackedStringArray()
	for n: StringName in _player.get_animation_list():
		if AnimationCatalog.is_review_clip(n):
			review.append(String(n))
	review.sort()
	names.append_array(review)
	return names


func _build_ghosts() -> void:
	for g: Node3D in _ghosts:
		g.get_parent().remove_child(g)
		g.queue_free()
	_ghosts.clear()
	_ghost_players.clear()
	_ghost_offsets.clear()
	if _model_scene == null or _ghost_parent == null:
		return
	for k: int in range(1, onion_count + 1):
		for side: int in [-1, 1]:
			var ghost: Node3D = _model_scene.instantiate() as Node3D
			ghost.name = "OnionGhost%s%d" % ["Past" if side < 0 else "Next", k]
			_ghost_parent.add_child(ghost)
			var tint: Color = GHOST_PAST if side < 0 else GHOST_FUTURE
			tint.a /= k
			var mat: StandardMaterial3D = _ghost_material(tint)
			for mesh: Node in ghost.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = mesh as MeshInstance3D
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var gp: AnimationPlayer = ghost.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			gp.play(clip, 0.0)
			gp.speed_scale = 0.0
			_ghosts.append(ghost)
			_ghost_players.append(gp)
			_ghost_offsets.append(side * k * onion_step_frames)


static func _ghost_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.no_depth_test = false
	mat.render_priority = -1
	return mat


func _set_ghosts_visible(value: bool) -> void:
	for g: Node3D in _ghosts:
		g.visible = value


# --- Panel ---------------------------------------------------------------------------------

func _build_panel(ui_root: Control) -> void:
	_panel = PanelContainer.new()
	_panel.name = "AnimationReviewPanel"
	# Takes the place of the lab's right-hand shader panel while review mode is on.
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -380.0
	_panel.offset_right = -16.0
	_panel.offset_top = 16.0
	_panel.offset_bottom = -16.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.12, 0.92)
	style.border_color = Color(0.95, 0.7, 0.35, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.visible = false
	_panel.clip_contents = true
	ui_root.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)
	var title := Label.new()
	title.text = "ANIMATION REVIEW"
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.5))
	top.add_child(title)
	_clip_option = OptionButton.new()
	_clip_option.focus_mode = Control.FOCUS_NONE
	_clip_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clip_option.item_selected.connect(func(i: int) -> void: select_clip(StringName(_clip_option.get_item_text(i))))
	top.add_child(_clip_option)
	_frame_label = Label.new()
	_frame_label.add_theme_font_size_override("font_size", 20)
	box.add_child(_frame_label)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	box.add_child(controls)
	controls.add_child(_button("◀ Frame", func() -> void: step(-1)))
	_play_button = _button("Play", toggle_play)
	_play_button.custom_minimum_size = Vector2(64, 0)
	controls.add_child(_play_button)
	controls.add_child(_button("Frame ▶", func() -> void: step(1)))
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 6)
	box.add_child(options)
	var speed_label := Label.new()
	speed_label.text = "Speed"
	options.add_child(speed_label)
	_speed_option = OptionButton.new()
	_speed_option.focus_mode = Control.FOCUS_NONE
	for s: float in SPEEDS:
		_speed_option.add_item("%sx" % s)
	_speed_option.select(SPEEDS.find(speed))
	_speed_option.item_selected.connect(func(i: int) -> void: speed = SPEEDS[i])
	options.add_child(_speed_option)
	var overlays := HBoxContainer.new()
	overlays.add_theme_constant_override("separation", 6)
	box.add_child(overlays)
	_onion_check = CheckBox.new()
	_onion_check.text = "Onion skins"
	_onion_check.focus_mode = Control.FOCUS_NONE
	_onion_check.button_pressed = onion_enabled
	_onion_check.toggled.connect(set_onion)
	overlays.add_child(_onion_check)
	_mocap_check = CheckBox.new()
	_mocap_check.text = "Mocap skeleton"
	_mocap_check.tooltip_text = "Green: the captured fighter. Red: from the model's joint to the real one."
	_mocap_check.focus_mode = Control.FOCUS_NONE
	_mocap_check.button_pressed = mocap_enabled
	_mocap_check.toggled.connect(set_mocap)
	overlays.add_child(_mocap_check)

	_scrub = HSlider.new()
	_scrub.min_value = 0
	_scrub.step = 1
	_scrub.focus_mode = Control.FOCUS_NONE
	_scrub.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			playing = false
			set_frame(int(v)))
	box.add_child(_scrub)
	_mocap_label = Label.new()
	_mocap_label.add_theme_font_size_override("font_size", 12)
	_mocap_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
	_mocap_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mocap_label.visible = false
	box.add_child(_mocap_label)

	var note_row := HBoxContainer.new()
	box.add_child(note_row)
	_note_edit = LineEdit.new()
	_note_edit.placeholder_text = "Note for this frame…"
	_note_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_edit.text_submitted.connect(func(t: String) -> void: _submit_note())
	note_row.add_child(_note_edit)
	var note_buttons := HBoxContainer.new()
	box.add_child(note_buttons)
	note_buttons.add_child(_button("Pin note to this frame", _submit_note))
	note_buttons.add_child(_button("Delete selected note", func() -> void:
		var sel: PackedInt32Array = _note_list.get_selected_items()
		if not sel.is_empty():
			remove_note(sel[0])))

	_note_list = ItemList.new()
	_note_list.custom_minimum_size = Vector2(0, 72)
	_note_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_note_list.focus_mode = Control.FOCUS_NONE
	_note_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_note_list.item_selected.connect(func(i: int) -> void:
		if i < notes.size():
			playing = false
			set_frame(int(notes[i]["frame"])))
	box.add_child(_note_list)

	var hint := Label.new()
	hint.text = "Space play · ←/→ step · O onion skins · M mocap skeleton\nNotes save to docs/animation_notes/<clip>.md"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	box.add_child(hint)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


func _submit_note() -> void:
	if _note_edit == null:
		return
	add_note(_note_edit.text)
	_note_edit.text = ""
	_note_edit.release_focus()


func _refresh_clip_list() -> void:
	if _clip_option == null:
		return
	_clip_option.clear()
	for n: String in _clip_names():
		_clip_option.add_item(n)


func _refresh_notes() -> void:
	if _note_list == null:
		return
	_note_list.clear()
	for note: Dictionary in notes:
		_note_list.add_item("Frame %d (%.2fs): %s" % [note["frame"], note["time"], note["text"]])


func _update_labels() -> void:
	if _frame_label != null:
		_frame_label.text = "Frame %d / %d · %.3fs" % [current_frame(), frame_count(), time]
	if _play_button != null:
		_play_button.text = "Pause" if playing else "Play"
	if _scrub != null:
		_syncing = true
		_scrub.value = current_frame()
		_syncing = false
	if _mocap_label != null:
		_mocap_label.visible = mocap_overlay.visible
		if mocap_overlay.visible:
			_mocap_label.text = mocap_readout(mocap_overlay.gaps(current_frame()))


## What the captured body is doing at this frame that the model can't (T-045).
static func mocap_readout(g: Dictionary) -> String:
	if g.is_empty():
		return ""
	var twist := func(v: Variant) -> String: return "arm straight" if v == null else "%+d°" % int(v)
	var heel := func(v: Variant) -> String: return "foot up" if v == null else "%.1f cm" % float(v)
	return "\n".join([
		"Green: captured fighter. Red: model joint → real joint.",
		"What the real body does here that the model can't:",
		"• Shoulder moved on ribcage: L %.1f · R %.1f cm (no collarbone)" % [g["girdle_L"], g["girdle_R"]],
		"• Forearm twist: L %s · R %s (no twist bone)" % [twist.call(g["twist_L"]), twist.call(g["twist_R"])],
		"• Heel up on the ball: L %s · R %s (rigid foot)" % [heel.call(g["heel_L"]), heel.call(g["heel_R"])],
		"• Hips-to-ribs twist: %+d°" % int(g["spine_twist"]),
	])
