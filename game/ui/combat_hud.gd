class_name CombatHUD
extends Control

## Native-resolution Combat HUD (T-023 / T-072):
## - Top-left: Naruto-style horizontal SageScrollWidget (4 sumi-e ink jutsu icon slots,
##   2 active on LB/RB & Q/E, plus sumi-e calligraphy Chakra Word adorning the scroll edge)
## - Directly below the scroll: Compact Vitals panel (Nature, HP bar, Chakra bar with
##   insufficient flash + [WEAVING] pause indicator, and active Infusion badge)
## - Top-center: Encounter wave banner
## - Bottom-center: Live weaving sign trail pill (shakes on fizzle)
## - Bottom-right: Compact controls legend
## Driven purely by upward signals (zero polling of player internals).

signal respawn_requested

const MAX_SCROLLS := 4
const SIGN_GLYPHS: PackedStringArray = ["↑", "→", "↓", "←"]

@export var chakra_liquid_profile: ChakraLiquidProfile = preload("res://ui/chakra_liquid_profile.tres")

@export var insufficient_flash_duration: float = 0.42
@export var fizzle_shake_duration: float = 0.36
@export var fizzle_shake_amplitude: float = 10.0
## The lab owns different panel and reload shortcuts from the arena.
@export var shader_lab_controls: bool = false

var _current_chakra: float = 100.0
var _max_chakra: float = 100.0
var _current_health: float = 100.0
var _max_health: float = 100.0
var _nature_color: Color = Color(1.0, 0.48, 0.24, 1.0)
var _nature_name: String = "Fire"
var _is_weaving: bool = false
var _jutsu_rank: int = 1
var _carried_jutsu: Array[JutsuDef] = []
var _available_words: Array[ChakraWordDef] = []
var _active_word: ChakraWordDef
var _active_word_empowered: bool = false
var _active_word_remaining: float = 0.0
var _active_word_duration: float = 0.0
var _power_words: Array[ChakraWordDef] = []
var _infusion_remaining: float = 0.0
var _woven_glyphs: PackedStringArray = PackedStringArray()

var _flash_timer: float = 0.0
var _shake_timer: float = 0.0
var _shake_phase: float = 0.0
var _trail_base_pos: Vector2 = Vector2.ZERO

var _sage_scroll: SageScrollWidget
var _hp_bar: ProgressBar
var _hp_label: Label
var _chakra_bar: ProgressBar
var _chakra_fill_style: StyleBoxFlat
var _chakra_liquid: ShaderMaterial
var _display_chakra: float = 1.0
var _chakra_label: Label
var _nature_label: Label
var _infusion_label: Label
var _enhancement_slot_label: Label
var _power_slot_labels: Array[Label] = []
var _wave_label: Label
var _trail_panel: PanelContainer
var _trail_label: Label
var _controls_label: Label
var _ammo_label: Label
var _ammo_recharge_label: Label
var _ammo_bar: ProgressBar
var _power_hint_label: Label
var _style_name: String = "Gentle Palm"
var _tool_name: String = "Kunai"
var _tool_is_spin: bool = false
var _tool_ammo_ref: ToolAmmo
var _ammo_available: int = 3
var _ammo_capacity: int = 3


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
	_refresh_scroll()
	_refresh_word_slots()
	_refresh_trail()


func _process(delta: float) -> void:
	var target: float = clampf(_current_chakra / _max_chakra, 0.0, 1.0)
	_display_chakra = minf(target, move_toward(_display_chakra, target, chakra_liquid_profile.refill_per_second * delta))
	if _chakra_liquid != null:
		_chakra_liquid.set_shader_parameter("fill_value", _display_chakra)
	if _tool_ammo_ref != null and _ammo_available < _ammo_capacity:
		_refresh_ammo()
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
	if not player.tool_changed.is_connected(on_tool_changed):
		player.tool_changed.connect(on_tool_changed)
	if not player.tool_ammo_changed.is_connected(on_tool_ammo_changed):
		player.tool_ammo_changed.connect(on_tool_ammo_changed)
	if not player.style_changed.is_connected(on_style_changed):
		player.style_changed.connect(on_style_changed)
	_tool_ammo_ref = player.tool_ammo
	on_tool_changed(StringName(player.ninja_tool))
	on_tool_ammo_changed(player.tool_ammo.available(), player.tool_ammo.capacity)
	if player.taijutsu_style != null:
		on_style_changed(player.taijutsu_style)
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
	if not player.jutsu_slot_cast.is_connected(on_jutsu_slot_cast):
		player.jutsu_slot_cast.connect(on_jutsu_slot_cast)
	if not player.jutsu_cast_succeeded.is_connected(on_jutsu_cast_succeeded):
		player.jutsu_cast_succeeded.connect(on_jutsu_cast_succeeded)
	if not player.jutsu_fizzled.is_connected(on_jutsu_fizzled):
		player.jutsu_fizzled.connect(on_jutsu_fizzled)
	if not player.infusion_changed.is_connected(on_infusion_changed):
		player.infusion_changed.connect(on_infusion_changed)
	if not player.chakra_word_changed.is_connected(on_chakra_word_changed):
		player.chakra_word_changed.connect(on_chakra_word_changed)
	if not player.available_chakra_words_changed.is_connected(on_available_chakra_words_changed):
		player.available_chakra_words_changed.connect(on_available_chakra_words_changed)
	if not player.power_words_changed.is_connected(on_power_words_changed):
		player.power_words_changed.connect(on_power_words_changed)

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
	on_available_chakra_words_changed(player.available_chakra_words())
	on_chakra_word_changed(player.chakra_word.active_word, player.chakra_word.empowered, player.chakra_word.remaining, player.chakra_word.duration)
	on_power_words_changed(player.chakra_word.power_words())
	on_infusion_changed(player.infusion.remaining)


func bind_encounter(director: EncounterDirector) -> void:
	if director == null:
		return
	if not director.wave_started.is_connected(on_wave_started):
		director.wave_started.connect(on_wave_started)
	if not director.room_cleared.is_connected(on_room_cleared):
		director.room_cleared.connect(on_room_cleared)


func on_tool_changed(tool_id: StringName) -> void:
	var def: NinjaToolDef = NinjaToolDef.find(tool_id)
	_tool_name = def.display_name if def != null and not def.display_name.is_empty() else String(tool_id).replace("_", " ").capitalize()
	_tool_is_spin = def != null and def.b_action == NinjaToolDef.BAction.TWIN_SPIN
	_refresh_ammo()


func on_style_changed(style: TaijutsuStyle) -> void:
	if style == null:
		return
	_style_name = style.display_name
	_refresh_nature_header()


func on_tool_ammo_changed(count: int, capacity: int) -> void:
	_ammo_available = count
	_ammo_capacity = capacity
	_refresh_ammo()


func _refresh_ammo() -> void:
	var action_tag: String = "SPIN" if _tool_is_spin else "B"
	var rem: float = 0.0
	var progress: float = 1.0
	if _tool_ammo_ref != null and _ammo_available < _ammo_capacity:
		rem = _tool_ammo_ref.next_recharge_remaining()
		progress = _tool_ammo_ref.next_recharge_progress()
	if _ammo_label != null:
		_ammo_label.text = "%s   %s: %d / %d" % [_tool_name.to_upper(), action_tag, _ammo_available, _ammo_capacity]
	if _ammo_recharge_label != null:
		_ammo_recharge_label.text = "%.1fs" % rem if rem > 0.0 else ""
		_ammo_recharge_label.visible = rem > 0.0
	if _ammo_bar != null:
		_ammo_bar.visible = _ammo_available < _ammo_capacity
		_ammo_bar.value = progress * 100.0


func _refresh_nature_header() -> void:
	if _nature_label != null:
		_nature_label.text = "%s  ·  %s" % [_nature_name.to_upper(), _style_name.to_upper()]
		_nature_label.add_theme_color_override("font_color", _nature_color.lightened(0.25))


func on_health_changed(current: float, maximum: float) -> void:
	_current_health = current
	_max_health = maxf(1.0, maximum)
	_refresh_bars()


func on_chakra_changed(current: float, maximum: float) -> void:
	_current_chakra = current
	_max_chakra = maxf(1.0, maximum)
	_refresh_bars()
	if _sage_scroll != null:
		_sage_scroll.set_chakra(_current_chakra)


func on_chakra_insufficient(_cost: float) -> void:
	_flash_timer = insufficient_flash_duration
	_update_chakra_bar_color()


func on_nature_changed(new_nature: Nature) -> void:
	if new_nature == null:
		return
	_nature_color = new_nature.effect_color
	_nature_name = new_nature.display_name
	_refresh_nature_header()
	if _sage_scroll != null:
		_sage_scroll.set_nature_color(_nature_color)
	_update_chakra_bar_color()


func on_carried_jutsu_changed(jutsu_list: Array[JutsuDef]) -> void:
	_carried_jutsu = jutsu_list.duplicate()
	_refresh_scroll()


func on_jutsu_slot_cast(slot_index: int, _jutsu: JutsuDef) -> void:
	if _sage_scroll != null:
		_sage_scroll.flash_slot(slot_index)


func on_available_chakra_words_changed(words: Array[ChakraWordDef]) -> void:
	_available_words = words.duplicate()
	if _sage_scroll != null:
		_sage_scroll.set_available_words(_available_words)
	_refresh_word_slots()


func on_chakra_word_changed(word: ChakraWordDef, empowered: bool, remaining: float, duration: float) -> void:
	_active_word = word
	_active_word_empowered = empowered
	_active_word_remaining = remaining
	_active_word_duration = duration
	if word != null and _is_weaving:
		_is_weaving = false
		_woven_glyphs.clear()
		_refresh_bars()
		_refresh_trail()
	if _sage_scroll != null:
		_sage_scroll.set_active_word(word, empowered, remaining, duration)
	_refresh_word_slots()


func on_power_words_changed(words: Array[ChakraWordDef]) -> void:
	_power_words = words.duplicate()
	if _is_weaving and not words.is_empty():
		_is_weaving = false
		_woven_glyphs.clear()
		_refresh_bars()
		_refresh_trail()
	_refresh_word_slots()


func on_infusion_changed(remaining: float) -> void:
	_infusion_remaining = remaining
	_refresh_infusion()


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
	return _sage_scroll.slot_count() if _sage_scroll != null else mini(_carried_jutsu.size(), MAX_SCROLLS)


func is_scroll_affordable(index: int) -> bool:
	return _sage_scroll.is_slot_affordable(index) if _sage_scroll != null else false


func active_chakra_word_name() -> String:
	return _active_word.display_name if _active_word != null else ""


func is_active_chakra_word_empowered() -> bool:
	return _active_word != null and _active_word_empowered


func enhancement_slot_text() -> String:
	return _enhancement_slot_label.text if _enhancement_slot_label != null else ""


func power_word_slot_names() -> Array[String]:
	var names: Array[String] = []
	for w: ChakraWordDef in _power_words:
		if w != null:
			names.append(w.display_name)
	return names


func stored_power_words() -> Array[ChakraWordDef]:
	return _power_words.duplicate()


func trail_text() -> String:
	return _trail_label.text if _trail_label != null else ""


func _build_layout() -> void:
	# Top-left: Wide horizontal Naruto-style sage scroll with 4 sumi-e ink jutsu slots
	# and sumi-e calligraphy chakra words adorning the scroll edge.
	_sage_scroll = SageScrollWidget.new()
	_sage_scroll.name = "SageScrollWidget"
	_sage_scroll.position = Vector2(18.0, 14.0)
	add_child(_sage_scroll)

	# Directly below the sage scroll: Compact HP + Chakra + Nature vitals panel.
	var vitals_panel := PanelContainer.new()
	vitals_panel.name = "VitalsPanel"
	vitals_panel.position = Vector2(36.0, 190.0)
	vitals_panel.custom_minimum_size = Vector2(412.0, 0.0)
	vitals_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.07, 0.08, 0.86), Color(0.72, 0.56, 0.28, 0.62)))
	add_child(vitals_panel)

	var v_margin := MarginContainer.new()
	v_margin.add_theme_constant_override("margin_left", 12)
	v_margin.add_theme_constant_override("margin_right", 12)
	v_margin.add_theme_constant_override("margin_top", 8)
	v_margin.add_theme_constant_override("margin_bottom", 8)
	vitals_panel.add_child(v_margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	v_margin.add_child(vbox)

	var ammo_row := HBoxContainer.new()
	ammo_row.name = "ToolAmmoRow"
	vbox.add_child(ammo_row)

	_ammo_label = Label.new()
	_ammo_label.name = "ToolAmmo"
	_ammo_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ammo_label.add_theme_font_size_override("font_size", 14)
	ammo_row.add_child(_ammo_label)

	_ammo_recharge_label = Label.new()
	_ammo_recharge_label.name = "ToolRechargeTimer"
	_ammo_recharge_label.add_theme_font_size_override("font_size", 12)
	_ammo_recharge_label.add_theme_color_override("font_color", Color(0.92, 0.84, 0.50, 0.95))
	_ammo_recharge_label.visible = false
	ammo_row.add_child(_ammo_recharge_label)

	_ammo_bar = ProgressBar.new()
	_ammo_bar.name = "ToolRechargeBar"
	_ammo_bar.custom_minimum_size = Vector2(380.0, 5.0)
	_ammo_bar.show_percentage = false
	_ammo_bar.visible = false
	_ammo_bar.add_theme_stylebox_override("background", _bar_bg_style())
	_ammo_bar.add_theme_stylebox_override("fill", _bar_fill_style(Color(0.86, 0.78, 0.44, 1.0)))
	vbox.add_child(_ammo_bar)
	_refresh_ammo()

	var header_row := HBoxContainer.new()
	vbox.add_child(header_row)

	_nature_label = Label.new()
	_nature_label.text = "NATURE: FIRE"
	_nature_label.add_theme_font_size_override("font_size", 14)
	_nature_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_nature_label)

	_infusion_label = Label.new()
	_infusion_label.text = ""
	_infusion_label.add_theme_font_size_override("font_size", 13)
	_infusion_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.52, 1.0))
	header_row.add_child(_infusion_label)

	_hp_label = Label.new()
	_hp_label.text = "HP 100/100"
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_label.add_theme_color_override("font_color", Color(0.95, 0.62, 0.58, 1.0))
	header_row.add_child(_hp_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(380.0, 11.0)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", _bar_bg_style())
	_hp_bar.add_theme_stylebox_override("fill", _bar_fill_style(Color(0.84, 0.28, 0.30, 1.0)))
	vbox.add_child(_hp_bar)

	_chakra_label = Label.new()
	_chakra_label.text = "CHAKRA 100 / 100"
	_chakra_label.add_theme_font_size_override("font_size", 14)
	_chakra_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98, 1.0))
	vbox.add_child(_chakra_label)

	_chakra_bar = ProgressBar.new()
	_chakra_bar.custom_minimum_size = Vector2(380.0, 17.0)
	_chakra_bar.show_percentage = false
	_chakra_bar.add_theme_stylebox_override("background", _bar_bg_style())
	_chakra_fill_style = _bar_fill_style(_nature_color)
	_chakra_bar.add_theme_stylebox_override("fill", _chakra_fill_style)
	vbox.add_child(_chakra_bar)
	_chakra_bar.add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	var liquid := ColorRect.new()
	liquid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	liquid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chakra_liquid = ShaderMaterial.new()
	_chakra_liquid.shader = preload("res://ui/chakra_liquid.gdshader")
	_chakra_liquid.set_shader_parameter("wave_amplitude", chakra_liquid_profile.wave_amplitude)
	_chakra_liquid.set_shader_parameter("wave_speed", chakra_liquid_profile.wave_speed)
	_chakra_liquid.set_shader_parameter("ring_width", chakra_liquid_profile.ring_width)
	liquid.material = _chakra_liquid
	_chakra_bar.add_child(liquid)

	# T-084: Three word slots (1 enhancement + timer, 2 stored power words).
	var word_row := HBoxContainer.new()
	word_row.name = "WordSlotsRow"
	word_row.add_theme_constant_override("separation", 8)
	vbox.add_child(word_row)

	_enhancement_slot_label = Label.new()
	_enhancement_slot_label.name = "EnhancementSlotLabel"
	_enhancement_slot_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enhancement_slot_label.add_theme_font_size_override("font_size", 12)
	word_row.add_child(_enhancement_slot_label)

	_power_slot_labels.clear()
	for i: int in range(ChakraWordState.MAX_POWER_WORDS):
		var slot_lbl := Label.new()
		slot_lbl.name = "PowerSlotLabel%d" % (i + 1)
		slot_lbl.add_theme_font_size_override("font_size", 12)
		word_row.add_child(slot_lbl)
		_power_slot_labels.append(slot_lbl)

	_power_hint_label = Label.new()
	_power_hint_label.name = "PowerRecipesLabel"
	_power_hint_label.add_theme_font_size_override("font_size", 11)
	_power_hint_label.add_theme_color_override("font_color", Color(0.62, 0.66, 0.74, 0.84))
	vbox.add_child(_power_hint_label)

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
	controls_panel.offset_left = -560.0
	controls_panel.offset_top = -136.0 if shader_lab_controls else -116.0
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
		"Move + aim: WASD / L-Stick   Dash: Space / A\n"
		+ "Strike: LMB/X (Light)  RMB/Y (Tool link)  F/B (Throw/Spin)   Jutsu: LB/Q/1 & RB/E/2\n"
		+ "Weave: Shift/RT + Arrows/R-Stick  ·  Wire: Ctrl/LT + Arrows/R-Stick\n"
		+ ("[F3/Start] Run picks   [H/View] Panels   [P] Pause\n[Tab] Nature   [F1] Res   [R] Reload shaders" if shader_lab_controls
			else "[Tab] Nature   [F1] Res   [F2/Start] Run picks + Visuals   [R] Respawn")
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
		_display_chakra = minf(_display_chakra, clampf(_current_chakra / _max_chakra, 0.0, 1.0))
		if _chakra_liquid != null:
			_chakra_liquid.set_shader_parameter("fill_value", _display_chakra)
	if _chakra_label != null:
		var suffix: String = "  [WEAVING]" if _is_weaving else ""
		_chakra_label.text = "CHAKRA %d / %d%s" % [roundi(_current_chakra), roundi(_max_chakra), suffix]
	_update_chakra_bar_color()


func _refresh_infusion() -> void:
	if _infusion_label == null:
		return
	_infusion_label.text = "INFUSED %.1fs  " % _infusion_remaining if _infusion_remaining > 0.0 else ""


func _refresh_word_slots() -> void:
	if _enhancement_slot_label != null:
		if _active_word != null and _active_word_remaining > 0.0:
			_enhancement_slot_label.text = "ENHANCE: %s %.1fs" % [_active_word.display_name.to_upper(), _active_word_remaining]
			_enhancement_slot_label.add_theme_color_override("font_color", _nature_color.lightened(0.22))
		else:
			var hint: String = ""
			for w: ChakraWordDef in _available_words:
				if w != null and w.is_enhancement():
					hint = " (%s)" % _format_recipe(w.recipe)
					break
			_enhancement_slot_label.text = "ENHANCE: —%s" % hint
			_enhancement_slot_label.add_theme_color_override("font_color", Color(0.64, 0.67, 0.74, 0.85))
	for i: int in range(_power_slot_labels.size()):
		var lbl: Label = _power_slot_labels[i]
		if i < _power_words.size() and _power_words[i] != null:
			lbl.text = "[P%d: %s]" % [i + 1, _power_words[i].display_name.to_upper()]
			lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45, 1.0))
		else:
			lbl.text = "[P%d: —]" % (i + 1)
			lbl.add_theme_color_override("font_color", Color(0.55, 0.58, 0.66, 0.78))
	if _power_hint_label != null:
		var hints: PackedStringArray = PackedStringArray()
		for w: ChakraWordDef in _available_words:
			if w != null and w.is_power_word():
				hints.append("%s (%s)" % [w.display_name, _format_recipe(w.recipe)])
		_power_hint_label.text = "Power: " + "  ·  ".join(hints) if not hints.is_empty() else ""
		_power_hint_label.visible = not hints.is_empty()


func _format_recipe(signs: Array[int]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for s: int in signs:
		parts.append(SIGN_GLYPHS[s] if s >= 0 and s < SIGN_GLYPHS.size() else "?")
	return " ".join(parts)


func _refresh_scroll() -> void:
	if _sage_scroll == null:
		return
	_sage_scroll.set_jutsu_slots(_carried_jutsu, _jutsu_rank)
	_sage_scroll.set_chakra(_current_chakra)
	_sage_scroll.set_nature_color(_nature_color)
	_sage_scroll.set_available_words(_available_words)
	_sage_scroll.set_active_word(_active_word, _active_word_empowered, _active_word_remaining, _active_word_duration)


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

	if _chakra_liquid != null:
		_chakra_liquid.set_shader_parameter("fill_colour", _chakra_fill_style.bg_color)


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


func _panel_style(bg: Color, border: Color = Color(0.45, 0.54, 0.74, 0.55)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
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
