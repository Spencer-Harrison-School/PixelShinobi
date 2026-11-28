class_name CombatHUD
extends Control

## Native-resolution Milestone 1 Combat HUD (T-023):
## - Chakra bar (current/max, flashes on insufficient, weaving pause badge) + compact HP bar
## - Known-jutsu scroll list (up to 4 entries: name, sign arrows, cost; greyed when unaffordable)
## - Sign trail (woven glyphs as flicked; clears on release/cancel; shakes on fizzle)
## Driven purely by signals (no polling of player internals).

signal respawn_requested

const MAX_SCROLLS := 4
const SIGN_GLYPHS: PackedStringArray = ["↑", "→", "↓", "←"]

@export var insufficient_flash_duration: float = 0.42
@export var fizzle_shake_duration: float = 0.36
@export var fizzle_shake_amplitude: float = 10.0

var _current_chakra: float = 100.0
var _max_chakra: float = 100.0
var _current_health: float = 100.0
var _max_health: float = 100.0
var _nature_color: Color = Color(1.0, 0.48, 0.24, 1.0)
var _nature_name: String = "Ember"
var _is_weaving: bool = false
var _jutsu_rank: int = 1
var _carried_jutsu: Array[JutsuDef] = []
var _woven_glyphs: PackedStringArray = PackedStringArray()

var _flash_timer: float = 0.0
var _shake_timer: float = 0.0
var _shake_phase: float = 0.0
var _trail_base_pos: Vector2 = Vector2.ZERO

var _hp_bar: ProgressBar
var _hp_label: Label
var _chakra_bar: ProgressBar
var _chakra_fill_style: StyleBoxFlat
var _chakra_label: Label
var _nature_label: Label
var _wave_label: Label
var _scrolls_box: VBoxContainer
var _scroll_rows: Array[Dictionary] = []
var _trail_panel: PanelContainer
var _trail_label: Label
var _prepared_label: Label
var _prepared_name: String = ""
var _infusion_remaining: float = 0.0
var _controls_label: Label


func _unhandled_key_input(event: InputEvent) -> void:
	# The HUD receives native-window input; ArenaWorld is in a render-only SubViewport.
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode in [KEY_R, KEY_F5]:
		get_viewport().set_input_as_handled()
		respawn_requested.emit()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_layout()
	_refresh_bars()
	_refresh_scrolls()
	_refresh_trail()


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		_update_chakra_bar_color()

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		_shake_phase += delta * 60.0
		if _trail_panel != null:
			var decay: float = _shake_timer / maxf(fizzle_shake_duration, 0.01)
			_trail_panel.position = _trail_base_pos + Vector2(sin(_shake_phase) * fizzle_shake_amplitude * decay, 0.0)
		if _shake_timer <= 0.0:
			_woven_glyphs.clear()
			if _trail_panel != null:
				_trail_panel.position = _trail_base_pos
			_refresh_trail()


## Connects only to upward signals (zero polling of player internals).
func bind_player(player: PlayerController) -> void:
	if player == null:
		return
	_jutsu_rank = player.jutsu_rank
	if not player.prepared_changed.is_connected(on_prepared_changed):
		player.prepared_changed.connect(on_prepared_changed)
	if not player.infusion_changed.is_connected(on_infusion_changed):
		player.infusion_changed.connect(on_infusion_changed)
	on_prepared_changed(player.prepared_jutsu)
	on_infusion_changed(player.infusion.remaining)
	if not player.health_changed.is_connected(on_health_changed):
		player.health_changed.connect(on_health_changed)
	if not player.chakra_changed.is_connected(on_chakra_changed):
		player.chakra_changed.connect(on_chakra_changed)
	if not player.chakra_insufficient.is_connected(on_chakra_insufficient):
		player.chakra_insufficient.connect(on_chakra_insufficient)
	if not player.nature_changed.is_connected(on_nature_changed):
		player.nature_changed.connect(on_nature_changed)
	if not player.carried_jutsu_changed.is_connected(on_carried_jutsu_changed):
		player.carried_jutsu_changed.connect(on_carried_jutsu_changed)
	if not player.jutsu_cast_succeeded.is_connected(on_jutsu_cast_succeeded):
		player.jutsu_cast_succeeded.connect(on_jutsu_cast_succeeded)
	if not player.jutsu_fizzled.is_connected(on_jutsu_fizzled):
		player.jutsu_fizzled.connect(on_jutsu_fizzled)

	if player.weave_input != null:
		if not player.weave_input.weave_started.is_connected(on_weave_started):
			player.weave_input.weave_started.connect(on_weave_started)
		if not player.weave_input.sign_added.is_connected(on_weave_sign_added):
			player.weave_input.sign_added.connect(on_weave_sign_added)
		if not player.weave_input.weave_released.is_connected(on_weave_released):
			player.weave_input.weave_released.connect(on_weave_released)
		if not player.weave_input.weave_cancelled.is_connected(on_weave_cancelled):
			player.weave_input.weave_cancelled.connect(on_weave_cancelled)

	# Seed initial display values once on bind.
	on_health_changed(player.health, player.max_health)
	on_chakra_changed(player.chakra_bar.current, player.chakra_bar.maximum)
	if player.nature != null:
		on_nature_changed(player.nature)
	on_carried_jutsu_changed(player.carried_jutsu)


func bind_encounter(director: EncounterDirector) -> void:
	if director == null:
		return
	if not director.wave_started.is_connected(on_wave_started):
		director.wave_started.connect(on_wave_started)
	if not director.room_cleared.is_connected(on_room_cleared):
		director.room_cleared.connect(on_room_cleared)


func on_health_changed(current: float, maximum: float) -> void:
	_current_health = current
	_max_health = maxf(1.0, maximum)
	_refresh_bars()


func on_chakra_changed(current: float, maximum: float) -> void:
	_current_chakra = current
	_max_chakra = maxf(1.0, maximum)
	_refresh_bars()
	_refresh_scroll_affordability()


func on_chakra_insufficient(_cost: float) -> void:
	_flash_timer = insufficient_flash_duration
	_update_chakra_bar_color()


func on_nature_changed(new_nature: Nature) -> void:
	if new_nature == null:
		return
	_nature_color = new_nature.effect_color
	_nature_name = new_nature.display_name
	if _nature_label != null:
		_nature_label.text = "NATURE: %s" % _nature_name.to_upper()
		_nature_label.add_theme_color_override("font_color", _nature_color.lightened(0.18))
	_update_chakra_bar_color()


func on_carried_jutsu_changed(jutsu_list: Array[JutsuDef]) -> void:
	_carried_jutsu = jutsu_list.duplicate()
	_refresh_scrolls()


func on_weave_started(mode: int) -> void:
	_is_weaving = true
	_shake_timer = 0.0
	_woven_glyphs.clear()
	if mode == WeaveResult.Mode.TWIN:
		_woven_glyphs.append("TWIN:")
	_refresh_bars()
	_refresh_trail()


func on_weave_sign_added(_hand: int, sign_dir: int) -> void:
	var glyph: String = SIGN_GLYPHS[sign_dir] if sign_dir >= 0 and sign_dir < SIGN_GLYPHS.size() else "?"
	_woven_glyphs.append(glyph)
	_refresh_trail()


func on_weave_released(_result: WeaveResult) -> void:
	_is_weaving = false
	_refresh_bars()
	if _shake_timer <= 0.0:
		_woven_glyphs.clear()
		_refresh_trail()


func on_weave_cancelled() -> void:
	_is_weaving = false
	_shake_timer = 0.0
	_woven_glyphs.clear()
	_refresh_bars()
	_refresh_trail()


func on_jutsu_cast_succeeded(_jutsu: JutsuDef, _cast: JutsuCast) -> void:
	_is_weaving = false
	_shake_timer = 0.0
	_woven_glyphs.clear()
	_refresh_bars()
	_refresh_trail()


func on_jutsu_fizzled(_weave: WeaveResult, reason: StringName) -> void:
	_is_weaving = false
	_shake_timer = fizzle_shake_duration
	_shake_phase = 0.0
	if _trail_panel != null:
		_trail_base_pos = _trail_panel.position
	if _woven_glyphs.is_empty():
		_woven_glyphs.append("FIZZLE" if reason != &"insufficient_chakra" else "LOW CHAKRA")
	_refresh_bars()
	_refresh_trail(true)


func on_wave_started(wave_index: int, count: int) -> void:
	if _wave_label != null:
		_wave_label.text = "WAVE %d  •  %d ENEMIES" % [wave_index + 1, count]
		_wave_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.68, 1.0))


func on_room_cleared() -> void:
	if _wave_label != null:
		_wave_label.text = "ROOM CLEARED  •  DOOR UNLOCKED"
		_wave_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68, 1.0))


func is_chakra_flashing() -> bool:
	return _flash_timer > 0.0


func is_trail_shaking() -> bool:
	return _shake_timer > 0.0


func scroll_entry_count() -> int:
	return _scroll_rows.size()


func is_scroll_affordable(index: int) -> bool:
	if index < 0 or index >= _scroll_rows.size():
		return false
	return bool(_scroll_rows[index]["affordable"])


func trail_text() -> String:
	return _trail_label.text if _trail_label != null else ""


func _build_layout() -> void:
	_prepared_label = Label.new()
	_prepared_label.position = Vector2(24, 175)
	_prepared_label.add_theme_font_size_override("font_size", 18)
	add_child(_prepared_label)
	_refresh_prepared()
	# Top-left: Health + Chakra + Nature panel
	var top_left := PanelContainer.new()
	top_left.name = "VitalsPanel"
	top_left.position = Vector2(20.0, 18.0)
	top_left.custom_minimum_size = Vector2(340.0, 0.0)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.07, 0.11, 0.86)))
	add_child(top_left)

	var v_margin := MarginContainer.new()
	v_margin.add_theme_constant_override("margin_left", 14)
	v_margin.add_theme_constant_override("margin_right", 14)
	v_margin.add_theme_constant_override("margin_top", 10)
	v_margin.add_theme_constant_override("margin_bottom", 10)
	top_left.add_child(v_margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	v_margin.add_child(vbox)

	var header_row := HBoxContainer.new()
	vbox.add_child(header_row)

	_nature_label = Label.new()
	_nature_label.text = "NATURE: EMBER"
	_nature_label.add_theme_font_size_override("font_size", 15)
	_nature_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_nature_label)

	_hp_label = Label.new()
	_hp_label.text = "HP 100/100"
	_hp_label.add_theme_font_size_override("font_size", 14)
	_hp_label.add_theme_color_override("font_color", Color(0.95, 0.62, 0.58, 1.0))
	header_row.add_child(_hp_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(300.0, 12.0)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", _bar_bg_style())
	_hp_bar.add_theme_stylebox_override("fill", _bar_fill_style(Color(0.84, 0.28, 0.30, 1.0)))
	vbox.add_child(_hp_bar)

	_chakra_label = Label.new()
	_chakra_label.text = "CHAKRA 100 / 100"
	_chakra_label.add_theme_font_size_override("font_size", 15)
	_chakra_label.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 1.0))
	vbox.add_child(_chakra_label)

	_chakra_bar = ProgressBar.new()
	_chakra_bar.custom_minimum_size = Vector2(300.0, 20.0)
	_chakra_bar.show_percentage = false
	_chakra_bar.add_theme_stylebox_override("background", _bar_bg_style())
	_chakra_fill_style = _bar_fill_style(_nature_color)
	_chakra_bar.add_theme_stylebox_override("fill", _chakra_fill_style)
	vbox.add_child(_chakra_bar)

	# Top-center: Encounter wave banner
	var wave_panel := PanelContainer.new()
	wave_panel.name = "WavePanel"
	wave_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	wave_panel.anchor_left = 0.5
	wave_panel.anchor_right = 0.5
	wave_panel.offset_left = -180.0
	wave_panel.offset_right = 180.0
	wave_panel.offset_top = 18.0
	wave_panel.offset_bottom = 54.0
	wave_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.07, 0.11, 0.80)))
	add_child(wave_panel)

	_wave_label = Label.new()
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wave_label.text = "SHINOBI ARENA"
	_wave_label.add_theme_font_size_override("font_size", 16)
	_wave_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78, 1.0))
	wave_panel.add_child(_wave_label)

	# Bottom-left: Known-jutsu scroll list (up to 4)
	var scroll_panel := PanelContainer.new()
	scroll_panel.name = "ScrollListPanel"
	scroll_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	scroll_panel.offset_left = 20.0
	scroll_panel.offset_top = -170.0
	scroll_panel.offset_right = 330.0
	scroll_panel.offset_bottom = -20.0
	scroll_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.07, 0.11, 0.84)))
	add_child(scroll_panel)

	var s_margin := MarginContainer.new()
	s_margin.add_theme_constant_override("margin_left", 12)
	s_margin.add_theme_constant_override("margin_right", 12)
	s_margin.add_theme_constant_override("margin_top", 10)
	s_margin.add_theme_constant_override("margin_bottom", 10)
	scroll_panel.add_child(s_margin)

	_scrolls_box = VBoxContainer.new()
	_scrolls_box.add_theme_constant_override("separation", 6)
	s_margin.add_child(_scrolls_box)

	# Bottom-center: Sign trail pill (complements 3D overhead weave display)
	_trail_panel = PanelContainer.new()
	_trail_panel.name = "SignTrailPanel"
	_trail_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_trail_panel.anchor_left = 0.5
	_trail_panel.anchor_right = 0.5
	_trail_panel.offset_left = -160.0
	_trail_panel.offset_right = 160.0
	_trail_panel.offset_top = -84.0
	_trail_panel.offset_bottom = -26.0
	_trail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trail_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.08, 0.14, 0.90)))
	_trail_panel.visible = false
	add_child(_trail_panel)

	_trail_label = Label.new()
	_trail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trail_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_trail_label.add_theme_font_size_override("font_size", 26)
	_trail_panel.add_child(_trail_label)

	# Bottom-right: Compact controls legend
	var controls_panel := PanelContainer.new()
	controls_panel.name = "ControlsPanel"
	controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	controls_panel.offset_left = -540.0
	controls_panel.offset_top = -116.0
	controls_panel.offset_right = -20.0
	controls_panel.offset_bottom = -20.0
	controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.06, 0.10, 0.78)))
	add_child(controls_panel)

	var c_margin := MarginContainer.new()
	c_margin.add_theme_constant_override("margin_left", 12)
	c_margin.add_theme_constant_override("margin_right", 12)
	c_margin.add_theme_constant_override("margin_top", 8)
	c_margin.add_theme_constant_override("margin_bottom", 8)
	controls_panel.add_child(c_margin)

	_controls_label = Label.new()
	_controls_label.add_theme_font_size_override("font_size", 13)
	_controls_label.add_theme_color_override("font_color", Color(0.82, 0.86, 0.94, 0.92))
	_controls_label.text = (
		"Move: WASD / L-Stick   Aim: Mouse / R-Stick\n"
		+ "Strike: LMB/X (Light)  RMB/Y (Heavy)  Space/A (Dash)\n"
		+ "Weave: Shift/RT + Arrows · RB/E Cast · Back/Backspace Clear   [Tab] Nature   [F1] Res   [F2] Visuals\n"
		+ "[R] Respawn / Restart arena"
	)
	c_margin.add_child(_controls_label)


func _refresh_bars() -> void:
	if _hp_bar != null:
		_hp_bar.max_value = _max_health
		_hp_bar.value = _current_health
	if _hp_label != null:
		_hp_label.text = "HP %d / %d" % [roundi(_current_health), roundi(_max_health)]
	if _chakra_bar != null:
		_chakra_bar.max_value = _max_chakra
		_chakra_bar.value = _current_chakra
	if _chakra_label != null:
		var suffix: String = "  [WEAVING]" if _is_weaving else ""
		_chakra_label.text = "CHAKRA %d / %d%s" % [roundi(_current_chakra), roundi(_max_chakra), suffix]
	_update_chakra_bar_color()


func _update_chakra_bar_color() -> void:
	if _chakra_fill_style == null:
		return
	if _flash_timer > 0.0:
		var pulse: float = 0.5 + 0.5 * sin(_flash_timer * 42.0)
		_chakra_fill_style.bg_color = Color(0.98, 0.24, 0.24, 1.0).lerp(Color(1.0, 0.72, 0.28, 1.0), pulse)
	elif _is_weaving:
		_chakra_fill_style.bg_color = _nature_color.lerp(Color(0.65, 0.72, 0.85, 1.0), 0.35)
	else:
		_chakra_fill_style.bg_color = _nature_color


func _refresh_scrolls() -> void:
	if _scrolls_box == null:
		return
	for child: Node in _scrolls_box.get_children():
		child.queue_free()
	_scroll_rows.clear()

	var title := Label.new()
	title.text = "JUTSU SCROLLS"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.72, 0.78, 0.90, 0.9))
	_scrolls_box.add_child(title)

	var count: int = mini(_carried_jutsu.size(), MAX_SCROLLS)
	for i: int in range(count):
		var j: JutsuDef = _carried_jutsu[i]
		if j == null:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_scrolls_box.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = j.display_name
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var recipe_lbl := Label.new()
		recipe_lbl.text = _format_recipe(j.recipe)
		recipe_lbl.add_theme_font_size_override("font_size", 18)
		row.add_child(recipe_lbl)

		var cost: float = j.cost_at(_jutsu_rank)
		var cost_lbl := Label.new()
		cost_lbl.text = "%d" % roundi(cost)
		cost_lbl.add_theme_font_size_override("font_size", 15)
		cost_lbl.custom_minimum_size = Vector2(34.0, 0.0)
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(cost_lbl)

		_scroll_rows.append({
			"jutsu": j,
			"cost": cost,
			"row": row,
			"name_lbl": name_lbl,
			"recipe_lbl": recipe_lbl,
			"cost_lbl": cost_lbl,
			"affordable": true,
		})

	_refresh_scroll_affordability()


func _refresh_scroll_affordability() -> void:
	for entry: Dictionary in _scroll_rows:
		var cost: float = float(entry["cost"])
		var affordable: bool = _current_chakra + 0.001 >= cost
		entry["affordable"] = affordable
		var row: Control = entry["row"] as Control
		var recipe_lbl: Label = entry["recipe_lbl"] as Label
		var cost_lbl: Label = entry["cost_lbl"] as Label
		if row != null:
			row.modulate = Color(1.0, 1.0, 1.0, 1.0) if affordable else Color(0.5, 0.52, 0.58, 0.55)
		if recipe_lbl != null:
			recipe_lbl.add_theme_color_override("font_color", _nature_color.lightened(0.2) if affordable else Color(0.65, 0.68, 0.72, 1.0))
		if cost_lbl != null:
			cost_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 1.0) if affordable else Color(0.85, 0.42, 0.42, 1.0))


func _refresh_trail(is_fizzle: bool = false) -> void:
	if _trail_panel == null or _trail_label == null:
		return
	var show_panel: bool = _is_weaving or not _woven_glyphs.is_empty() or _shake_timer > 0.0
	_trail_panel.visible = show_panel
	if not show_panel:
		_trail_label.text = ""
		return
	_trail_label.text = "  ".join(_woven_glyphs) if not _woven_glyphs.is_empty() else "WEAVING..."
	var col: Color = Color(0.95, 0.42, 0.40, 1.0) if is_fizzle else _nature_color.lightened(0.25)
	_trail_label.add_theme_color_override("font_color", col)


func _format_recipe(signs: Array[int]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for s: int in signs:
		parts.append(SIGN_GLYPHS[s] if s >= 0 and s < SIGN_GLYPHS.size() else "?")
	return " ".join(parts)


func _panel_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.45, 0.54, 0.74, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	return sb


func _bar_bg_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.13, 0.19, 1.0)
	sb.set_corner_radius_all(3)
	return sb


func _bar_fill_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(3)
	return sb


func on_prepared_changed(jutsu: JutsuDef) -> void:
	_prepared_name = jutsu.display_name if jutsu != null else ""
	_refresh_prepared()

func on_infusion_changed(remaining: float) -> void:
	_infusion_remaining = remaining
	_refresh_prepared()

func _refresh_prepared() -> void:
	if _prepared_label == null:
		return
	var ready: String = "READY: %s\nRB / E cast · Back / Backspace clear" % _prepared_name if not _prepared_name.is_empty() else "Weave to prepare · RB / E casts"
	var active: String = "  |  INFUSED %.1fs" % _infusion_remaining if _infusion_remaining > 0.0 else ""
	_prepared_label.text = ready + active
