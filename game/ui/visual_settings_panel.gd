class_name VisualSettingsPanel
extends Control
## Native-resolution toggleable Visual Settings drawer ([F2] or top-right button).
## Lets the player toggle every atmospheric, lighting, reflection, fog, distortion,
## water, bloom, and T3ssel8r geometry setting live in the starting room.

signal panel_toggled(is_open: bool)
signal freeze_enemies_toggled(frozen: bool)

const RESOLUTION_PRESETS: Array[Vector2i] = [
	Vector2i(640, 360),
	Vector2i(480, 270),
	Vector2i(320, 180),
]

const TOGGLE_SECTIONS: Array[Dictionary] = [
	{
		"header": "MANGA SCREENTONE (T-112)",
		"items": [
			{"prop": "screentone_enabled", "label": "Manga Screentone Post-Process"},
		],
	},
	{
		"header": "PIXEL-ART EXPERIMENTS (T-087)",
		"items": [
			{"prop": "sharp_bilinear_enabled", "label": "Sharp-Bilinear Upscale"},
			{"prop": "supersample_2x_enabled", "label": "2x Supersample Downsample"},
			{"prop": "texel_snapping_enabled", "label": "Texel Grid Light Snapping"},
			{"prop": "hybrid_bloom_enabled", "label": "Hybrid Native-Res Bloom"},
		],
	},
	{
		"header": "T3SSEL8R GEOMETRY & LIGHTING",
		"items": [
			{"prop": "hue_shift_enabled", "label": "Hue-Shifted Illumination"},
			{"prop": "quantized_lighting_enabled", "label": "Stepped Lighting Ramp"},
			{"prop": "quantize_shadow_penumbra", "label": "Stepped Shadow Penumbra"},
			{"prop": "edges_enabled", "label": "1px Geometry Edges"},
			{"prop": "camera_snap_enabled", "label": "Pixel Grid Camera Snap"},
			{"prop": "camera_subpixel_enabled", "label": "Subpixel Camera Motion"},
			{"prop": "rim_enabled", "label": "Rim Light Accents"},
			{"prop": "specular_enabled", "label": "Quantized Specular"},
		],
	},
	{
		"header": "SHADOWS, AO & GLOBAL ILLUMINATION",
		"items": [
			{"prop": "dynamic_shadows_enabled", "label": "Dynamic 3D Shadows"},
			{"prop": "ao_enabled", "label": "SSAO / Ambient Occlusion"},
			{"prop": "contact_shadows_enabled", "label": "Contact Shadows"},
			{"prop": "indirect_light_enabled", "label": "Global Illumination (SDFGI+SSIL)"},
			{"prop": "baked_lighting_enabled", "label": "Baked Lighting & Probes"},
			{"prop": "local_lights_enabled", "label": "Local Atmospheric Lights"},
		],
	},
	{
		"header": "ATMOSPHERE, WATER & REFLECTIONS",
		"items": [
			{"prop": "ssr_enabled", "label": "SSR (Screen-Space Reflections)"},
			{"prop": "wet_surfaces_enabled", "label": "Wet Surface Reflections"},
			{"prop": "water_enabled", "label": "Stylized Water Shader"},
			{"prop": "volumetric_fog_enabled", "label": "Volumetric Fog & Magical Mist"},
			{"prop": "fog_enabled", "label": "Atmospheric Distance Fog"},
			{"prop": "screen_space_distortion_enabled", "label": "Screen-Space Distortion"},
			{"prop": "emissions_enabled", "label": "HDR Emissions"},
			{"prop": "bloom_enabled", "label": "Restrained HDR Bloom / Glow"},
		],
	},
]

## Combat feel (T-064): strength sliders, not just on/off. Each writes a CombatFeedbackProfile
## multiplier; 1 is the authored feel and 0 turns the layer off.
const FEEL_SLIDERS: Array[Dictionary] = [
	{"prop": "shake_scale", "label": "Screen Shake"},
	{"prop": "rumble_scale", "label": "Controller Rumble"},
	{"prop": "flash_scale", "label": "Hit Flash"},
	{"prop": "hit_stop_scale", "label": "Hit Stop"},
]
const FEEL_TOGGLES: Array[Dictionary] = [
	{"prop": "rumble_enabled", "label": "Rumble"},
	{"prop": "style_vfx_enabled", "label": "Style & Nature Impact VFX"},
	{"prop": "damage_numbers_enabled", "label": "Damage Numbers"},
]
const SLIDER_MAX := 2.0
## T-078: dash smoke and ghost trail, written to the shared default DashVfxProfile.
const DASH_TOGGLES: Array[Dictionary] = [
	{"prop": "smoke_enabled", "label": "Dash Smoke Puff"},
	{"prop": "ghost_trail_enabled", "label": "Dash Ghost Trail"},
]

var _render_preset: OptionButton
var _run_picker: RunPicker
var _profile: VisualStyleProfile
## Shared with the player and sparring partner through the preload cache, so changes apply live.
var _feel: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
var _dash_vfx: DashVfxProfile = preload("res://render/vfx/default_dash_vfx_profile.tres")
var _dash_checkboxes: Dictionary = {} # prop_name -> CheckBox
var _sliders: Dictionary = {} # prop_name -> HSlider
var _slider_values: Dictionary = {} # prop_name -> Label
var _feel_checkboxes: Dictionary = {} # prop_name -> CheckBox
var _is_open: bool = false
var _enemies_frozen: bool = false
var _syncing_ui: bool = false

var _toggle_button: Button
var _drawer_panel: PanelContainer
var _res_button: Button
var _freeze_button: Button
var _checkboxes: Dictionary = {} # prop_name -> CheckBox


func _ready() -> void:
	add_to_group(&"gameplay_input_blockers")
	add_to_group(&"arena_settings")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_refresh_from_profile()
	_refresh_feel()


func _exit_tree() -> void:
	if _profile != null and _profile.changed.is_connected(_on_profile_changed):
		_profile.changed.disconnect(_on_profile_changed)


func bind_profile(profile: VisualStyleProfile) -> void:
	if _profile != null and _profile.changed.is_connected(_on_profile_changed):
		_profile.changed.disconnect(_on_profile_changed)
	_profile = profile
	if _profile != null and not _profile.changed.is_connected(_on_profile_changed):
		_profile.changed.connect(_on_profile_changed)
	_refresh_from_profile()


func set_panel_open(open: bool) -> void:
	_is_open = open
	if _drawer_panel != null:
		_drawer_panel.visible = _is_open
	if open and _run_picker != null:
		_run_picker.focus_first()
	elif not open:
		var focus: Control = get_viewport().gui_get_focus_owner()
		if focus != null and is_ancestor_of(focus):
			focus.release_focus()
	_update_header_button()
	panel_toggled.emit(_is_open)


func toggle_panel() -> void:
	set_panel_open(not _is_open)


func is_panel_open() -> bool:
	return _is_open


func set_all_enabled(enabled: bool) -> void:
	if _profile == null:
		return
	for key: String in get_toggle_keys():
		_profile.set(key, enabled)
	_refresh_from_profile()


func get_toggle_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for section: Dictionary in TOGGLE_SECTIONS:
		var items: Array = section["items"] as Array
		for item_var: Variant in items:
			var item: Dictionary = item_var as Dictionary
			keys.append(String(item["prop"]))
	return keys


func set_toggle(prop_name: String, enabled: bool) -> void:
	if _profile == null or not _checkboxes.has(prop_name):
		return
	_profile.set(prop_name, enabled)
	_refresh_from_profile()


func get_toggle(prop_name: String) -> bool:
	if _profile == null:
		return false
	return bool(_profile.get(prop_name))


func _build_ui() -> void:
	# Compact top-right toggle pill button (always clickable, never blocks gameplay elsewhere).
	_toggle_button = Button.new()
	_toggle_button.name = "VisualsToggleButton"
	_toggle_button.tooltip_text = "F2: settings. Click the world for mouse look, Esc for cursor. Right stick orbits, RT + stick weaves."
	_toggle_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toggle_button.offset_left = -255.0
	_toggle_button.offset_top = 18.0
	_toggle_button.offset_right = -20.0
	_toggle_button.offset_bottom = 52.0
	_toggle_button.focus_mode = Control.FOCUS_NONE
	_toggle_button.add_theme_font_size_override("font_size", 14)
	_toggle_button.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 1.0))
	_toggle_button.add_theme_stylebox_override("normal", _button_style(Color(0.08, 0.11, 0.19, 0.90), Color(0.45, 0.66, 0.95, 0.72)))
	_toggle_button.add_theme_stylebox_override("hover", _button_style(Color(0.14, 0.19, 0.30, 0.95), Color(0.62, 0.82, 1.0, 0.90)))
	_toggle_button.add_theme_stylebox_override("pressed", _button_style(Color(0.18, 0.25, 0.38, 0.96), Color(0.75, 0.90, 1.0, 1.0)))
	_toggle_button.pressed.connect(toggle_panel)
	add_child(_toggle_button)

	# Collapsible drawer panel anchored along the right side above the controls legend.
	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "VisualsDrawer"
	_drawer_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_drawer_panel.anchor_bottom = 1.0
	_drawer_panel.offset_left = -360.0
	_drawer_panel.offset_top = 60.0
	_drawer_panel.offset_right = -20.0
	_drawer_panel.offset_bottom = -124.0
	_drawer_panel.visible = _is_open
	_drawer_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.07, 0.12, 0.92)))
	add_child(_drawer_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_drawer_panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	# Quick action buttons row 1: All ON / All OFF / Resolution
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(action_row)

	var btn_all_on := _make_small_button("All ON", Color(0.16, 0.32, 0.28, 0.95))
	btn_all_on.pressed.connect(func() -> void: set_all_enabled(true))
	action_row.add_child(btn_all_on)

	var btn_all_off := _make_small_button("All OFF", Color(0.32, 0.16, 0.18, 0.95))
	btn_all_off.pressed.connect(func() -> void: set_all_enabled(false))
	action_row.add_child(btn_all_off)

	_res_button = _make_small_button("640x360", Color(0.14, 0.20, 0.34, 0.95))
	_res_button.pressed.connect(_on_toggle_resolution_pressed)
	action_row.add_child(_res_button)

	_freeze_button = _make_small_button("Freeze Foes", Color(0.22, 0.18, 0.32, 0.95))
	_freeze_button.pressed.connect(_on_toggle_freeze_pressed)
	action_row.add_child(_freeze_button)

	# Scrollable list of all individual visual technique toggles.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(list_vbox)

	_render_preset = OptionButton.new()
	_render_preset.name = "RenderPreset"
	_render_preset.allow_reselect = true
	_render_preset.add_item("Soft cel")
	_render_preset.add_item("Pixel art")
	_render_preset.add_item("Ink print")
	_render_preset.item_selected.connect(func(index: int) -> void:
		if _profile != null:
			if index == 2:
				_profile.apply_render_profile(load("res://render/ink_print_visual_style_profile.tres") as VisualStyleProfile)
			else:
				_profile.apply_render_preset(index == 0)
	)
	list_vbox.add_child(_render_preset)

	_run_picker = RunPicker.new()
	list_vbox.add_child(_run_picker)
	_checkboxes.clear()
	for section: Dictionary in TOGGLE_SECTIONS:
		var hdr := Label.new()
		hdr.text = String(section["header"])
		hdr.add_theme_font_size_override("font_size", 11)
		hdr.add_theme_color_override("font_color", Color(0.62, 0.78, 0.98, 0.95))
		list_vbox.add_child(hdr)

		var items: Array = section["items"] as Array
		for item_var: Variant in items:
			var item: Dictionary = item_var as Dictionary
			var prop_name: String = String(item["prop"])
			var cb := CheckBox.new()
			cb.name = "Toggle_%s" % prop_name
			cb.text = String(item["label"])
			cb.focus_mode = Control.FOCUS_NONE
			cb.add_theme_font_size_override("font_size", 13)
			cb.add_theme_color_override("font_color", Color(0.90, 0.93, 0.98, 1.0))
			cb.toggled.connect(func(pressed: bool) -> void: _on_checkbox_toggled(prop_name, pressed))
			list_vbox.add_child(cb)
			_checkboxes[prop_name] = cb

		var sep := HSeparator.new()
		sep.modulate = Color(0.45, 0.56, 0.78, 0.35)
		list_vbox.add_child(sep)

	_build_feel_section(list_vbox)


func _build_feel_section(list_vbox: VBoxContainer) -> void:
	var hdr := Label.new()
	hdr.text = "COMBAT FEEL"
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", Color(0.62, 0.78, 0.98, 0.95))
	list_vbox.add_child(hdr)
	_sliders.clear()
	_slider_values.clear()
	for item: Dictionary in FEEL_SLIDERS:
		var prop_name: String = String(item["prop"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		list_vbox.add_child(row)
		var label := Label.new()
		label.text = String(item["label"])
		label.custom_minimum_size.x = 118.0
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color(0.90, 0.93, 0.98, 1.0))
		row.add_child(label)
		var slider := HSlider.new()
		slider.name = "Slider_%s" % prop_name
		slider.min_value = 0.0
		slider.max_value = SLIDER_MAX
		slider.step = 0.05
		slider.focus_mode = Control.FOCUS_NONE
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(value: float) -> void: _on_slider_changed(prop_name, value))
		row.add_child(slider)
		var value_label := Label.new()
		value_label.custom_minimum_size.x = 40.0
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.add_theme_font_size_override("font_size", 12)
		value_label.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0, 1.0))
		row.add_child(value_label)
		_sliders[prop_name] = slider
		_slider_values[prop_name] = value_label
	_feel_checkboxes.clear()
	for item: Dictionary in FEEL_TOGGLES:
		var prop_name: String = String(item["prop"])
		var cb := CheckBox.new()
		cb.name = "Feel_%s" % prop_name
		cb.text = String(item["label"])
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", 13)
		cb.add_theme_color_override("font_color", Color(0.90, 0.93, 0.98, 1.0))
		cb.toggled.connect(func(pressed: bool) -> void: _on_feel_toggled(prop_name, pressed))
		list_vbox.add_child(cb)
		_feel_checkboxes[prop_name] = cb
	_dash_checkboxes.clear()
	for item: Dictionary in DASH_TOGGLES:
		var prop_name: String = String(item["prop"])
		var cb := CheckBox.new()
		cb.name = "Dash_%s" % prop_name
		cb.text = String(item["label"])
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", 13)
		cb.add_theme_color_override("font_color", Color(0.90, 0.93, 0.98, 1.0))
		cb.toggled.connect(func(pressed: bool) -> void:
			if not _syncing_ui and _dash_vfx != null:
				_dash_vfx.set(prop_name, pressed))
		list_vbox.add_child(cb)
		_dash_checkboxes[prop_name] = cb


## Bind a different combat-feel profile (defaults to the shared default profile).
func bind_feedback_profile(profile: CombatFeedbackProfile) -> void:
	_feel = profile
	_refresh_feel()


func set_feel_strength(prop_name: String, value: float) -> void:
	if _feel == null or not _sliders.has(prop_name):
		return
	_feel.set(prop_name, clampf(value, 0.0, SLIDER_MAX))
	_refresh_feel()


func get_feel_strength(prop_name: String) -> float:
	return float(_feel.get(prop_name)) if _feel != null else 0.0


func get_feel_slider_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for item: Dictionary in FEEL_SLIDERS:
		keys.append(String(item["prop"]))
	return keys


func _on_slider_changed(prop_name: String, value: float) -> void:
	if _slider_values.has(prop_name):
		(_slider_values[prop_name] as Label).text = "%d%%" % roundi(value * 100.0)
	if _syncing_ui or _feel == null:
		return
	_feel.set(prop_name, value)


func _on_feel_toggled(prop_name: String, pressed: bool) -> void:
	if _syncing_ui or _feel == null:
		return
	_feel.set(prop_name, pressed)


func _refresh_feel() -> void:
	var was_syncing: bool = _syncing_ui
	_syncing_ui = true
	if _feel != null:
		for prop_name: Variant in _sliders.keys():
			var key: String = String(prop_name)
			var value: float = float(_feel.get(key))
			(_sliders[key] as HSlider).value = value
			(_slider_values[key] as Label).text = "%d%%" % roundi(value * 100.0)
		for prop_name: Variant in _feel_checkboxes.keys():
			var key: String = String(prop_name)
			(_feel_checkboxes[key] as CheckBox).button_pressed = bool(_feel.get(key))
	if _dash_vfx != null:
		for prop_name: Variant in _dash_checkboxes.keys():
			var key: String = String(prop_name)
			(_dash_checkboxes[key] as CheckBox).button_pressed = bool(_dash_vfx.get(key))
	_syncing_ui = was_syncing


func _on_checkbox_toggled(prop_name: String, pressed: bool) -> void:
	if _syncing_ui or _profile == null:
		return
	_profile.set(prop_name, pressed)
	_update_header_button()


func _on_toggle_resolution_pressed() -> void:
	if _profile == null:
		return
	_profile.native_resolution_enabled = false
	var cur: Vector2i = _profile.internal_resolution
	var next_idx: int = 0
	for i: int in range(RESOLUTION_PRESETS.size()):
		if RESOLUTION_PRESETS[i] == cur:
			next_idx = (i + 1) % RESOLUTION_PRESETS.size()
			break
	_profile.internal_resolution = RESOLUTION_PRESETS[next_idx]
	_refresh_from_profile()


func _on_toggle_freeze_pressed() -> void:
	_enemies_frozen = not _enemies_frozen
	if _freeze_button != null:
		_freeze_button.text = "Unfreeze" if _enemies_frozen else "Freeze Foes"
	freeze_enemies_toggled.emit(_enemies_frozen)


func _on_profile_changed() -> void:
	_refresh_from_profile()


func _refresh_from_profile() -> void:
	if _render_preset != null and _profile != null:
		_render_preset.select(2 if _profile.ink_print_enabled else (0 if _profile.light_band_softness > 0.0 else 1))
	_syncing_ui = true
	if _profile != null:
		for prop_name: Variant in _checkboxes.keys():
			var key: String = String(prop_name)
			var cb: CheckBox = _checkboxes[key] as CheckBox
			if cb != null:
				cb.button_pressed = bool(_profile.get(key))
		if _res_button != null:
			_res_button.text = "Native" if _profile.native_resolution_enabled else "%dx%d" % [_profile.internal_resolution.x, _profile.internal_resolution.y]
	_syncing_ui = false
	_update_header_button()


func _update_header_button() -> void:
	if _toggle_button == null:
		return
	var total: int = _checkboxes.size()
	var active: int = 0
	if _profile != null:
		for prop_name: Variant in _checkboxes.keys():
			if bool(_profile.get(String(prop_name))):
				active += 1
	var arrow: String = "▼" if _is_open else "▶"
	_toggle_button.text = "%s [F2] RUN + VISUALS (%d/%d)" % [arrow, active, total]


func _make_small_button(label_text: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	btn.add_theme_stylebox_override("normal", _button_style(bg, Color(0.55, 0.68, 0.90, 0.55)))
	btn.add_theme_stylebox_override("hover", _button_style(bg.lightened(0.14), Color(0.75, 0.88, 1.0, 0.85)))
	return btn


func _panel_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.45, 0.60, 0.85, 0.62)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	return sb


func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func blocks_gameplay_input() -> bool:
	return _is_open or (_toggle_button != null and _toggle_button.get_global_rect().has_point(get_global_mouse_position()) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		toggle_panel()
		get_viewport().set_input_as_handled()
	elif _is_open and ((event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
		or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)):
		toggle_panel()
		get_viewport().set_input_as_handled()
