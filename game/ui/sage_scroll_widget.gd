class_name SageScrollWidget
extends Control
## Naruto-style horizontal sage scroll at the top-left of the Combat HUD (T-072):
## - Wide horizontal crimson-lacquered top roller cylinder with brass jikusaki end caps.
## - Aged washi parchment unrolled downward with a slim bottom weight rod.
## - 4 horizontal jutsu icon slots rendered in Japanese sumi-e ink black (2 active on LB/RB, 2 sealed).
## - Sumi-e ink calligraphy Chakra Word adorning the scroll's edge around the jutsu ink,
##   glowing with your nature's pigment and a brush-stroke duration bar when active.

const TOTAL_SLOTS := 4
const ACTIVE_SLOT_PROMPTS: PackedStringArray = ["LB·Q", "RB·E", "", ""]
const SIGN_GLYPHS: PackedStringArray = ["↑", "→", "↓", "←"]

const SEAL_ICON: Texture2D = preload("res://ui/icons/jutsu_seal.png")

const PARCHMENT_TOP := Color(0.945, 0.902, 0.808, 0.97)
const PARCHMENT_BOTTOM := Color(0.882, 0.820, 0.698, 0.97)
const INK_BLACK := Color(0.095, 0.075, 0.060, 1.0)
const INK_SOFT := Color(0.220, 0.175, 0.140, 0.78)
const INK_BORDER := Color(0.180, 0.130, 0.100, 0.85)
const HANKO_RED := Color(0.745, 0.165, 0.145, 0.96)
const LACQUER_DARK := Color(0.360, 0.085, 0.080, 1.0)
const LACQUER_MID := Color(0.660, 0.150, 0.135, 1.0)
const LACQUER_HIGHLIGHT := Color(0.840, 0.300, 0.240, 1.0)
const BRASS_DARK := Color(0.460, 0.340, 0.150, 1.0)
const BRASS_MID := Color(0.790, 0.630, 0.310, 1.0)
const BRASS_LIGHT := Color(0.960, 0.850, 0.540, 1.0)

var _jutsu_slots: Array[JutsuDef] = []
var _jutsu_rank: int = 1
var _current_chakra: float = 100.0
var _nature_color: Color = Color(1.0, 0.48, 0.24, 1.0)
var _available_words: Array[ChakraWordDef] = []
var _active_word: ChakraWordDef
var _active_empowered: bool = false
var _active_remaining: float = 0.0
var _active_duration: float = 0.0
var _slot_flash: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _word_flash: float = 0.0
var _pulse_time: float = 0.0

var _ink_font: Font
var _label_font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(448.0, 170.0)
	size = custom_minimum_size
	_init_fonts()
	queue_redraw()


func _init_fonts() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Yu Mincho", "MS Mincho", "BIZ UDMincho", "Hiragino Mincho ProN", "Noto Serif CJK JP", "Georgia", "Times New Roman"])
	sf.font_weight = 700
	_ink_font = sf

	var lf := SystemFont.new()
	lf.font_names = PackedStringArray(["Yu Gothic UI", "Segoe UI", "Meiryo", "Arial"])
	lf.font_weight = 700
	_label_font = lf


func _process(delta: float) -> void:
	var dirty: bool = false
	for i: int in range(TOTAL_SLOTS):
		if _slot_flash[i] > 0.0:
			_slot_flash[i] = maxf(0.0, _slot_flash[i] - delta * 2.8)
			dirty = true
	if _word_flash > 0.0:
		_word_flash = maxf(0.0, _word_flash - delta * 2.2)
		dirty = true
	if _active_word != null and _active_remaining > 0.0:
		_pulse_time += delta
		dirty = true
	if dirty:
		queue_redraw()


func set_jutsu_slots(jutsu_list: Array[JutsuDef], rank: int = 1) -> void:
	_jutsu_slots = jutsu_list.duplicate()
	_jutsu_rank = maxi(1, rank)
	queue_redraw()


func set_chakra(current: float) -> void:
	if not is_equal_approx(_current_chakra, current):
		_current_chakra = current
		queue_redraw()


func set_nature_color(col: Color) -> void:
	_nature_color = col
	queue_redraw()


func set_available_words(words: Array[ChakraWordDef]) -> void:
	_available_words = words.duplicate()
	queue_redraw()


func set_active_word(word: ChakraWordDef, empowered: bool, remaining: float, duration: float) -> void:
	var became_active: bool = word != null and (_active_word != word or (empowered and not _active_empowered))
	_active_word = word
	_active_empowered = empowered
	_active_remaining = remaining
	_active_duration = maxf(duration, 0.01)
	if became_active:
		_word_flash = 1.0
	queue_redraw()


func flash_slot(slot_index: int) -> void:
	if slot_index >= 0 and slot_index < TOTAL_SLOTS:
		_slot_flash[slot_index] = 1.0
		queue_redraw()


func slot_count() -> int:
	return mini(_jutsu_slots.size(), TOTAL_SLOTS)


func is_slot_affordable(index: int) -> bool:
	if index < 0 or index >= _jutsu_slots.size() or _jutsu_slots[index] == null:
		return false
	return _current_chakra + 0.001 >= _jutsu_slots[index].cost_at(_jutsu_rank)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var cap_w: float = 16.0
	var paper_left: float = cap_w + 4.0
	var paper_right: float = w - cap_w - 4.0
	var paper_w: float = paper_right - paper_left
	var roller_top: float = 4.0
	var roller_h: float = 20.0
	var paper_top: float = roller_top + roller_h - 3.0
	var bottom_rod_h: float = 10.0
	var paper_bottom: float = h - bottom_rod_h - 4.0
	var paper_rect := Rect2(paper_left, paper_top, paper_w, paper_bottom - paper_top)

	# 1. Soft drop shadow behind the unrolled scroll.
	draw_rect(Rect2(paper_rect.position + Vector2(3.0, 4.0), paper_rect.size), Color(0.02, 0.02, 0.04, 0.42))

	# 2. Aged washi parchment body (vertical warm gradient + delicate paper fibers).
	_draw_parchment(paper_rect)

	# 3. Sumi-e ink framing border & active Chakra Word aura along the scroll's edge.
	_draw_scroll_edge_frame(paper_rect)

	# 4. Horizontal row of 4 sumi-e ink jutsu icon slots.
	var slots_top: float = paper_rect.position.y + 10.0
	var edge_band_h: float = 38.0
	var slots_h: float = paper_rect.size.y - edge_band_h - 14.0
	var slots_rect := Rect2(paper_rect.position.x + 14.0, slots_top, paper_rect.size.x - 28.0, slots_h)
	_draw_jutsu_slots(slots_rect)

	# 5. Sumi-e ink calligraphy Chakra Word adorning the bottom & side edges around the jutsu ink.
	var word_band := Rect2(paper_rect.position.x + 10.0, paper_rect.end.y - edge_band_h - 4.0, paper_rect.size.x - 20.0, edge_band_h)
	_draw_chakra_word_edge(paper_rect, word_band)

	# 6. Cast shadow directly under the top horizontal scroll cylinder.
	draw_rect(Rect2(paper_left, paper_top, paper_w, 6.0), Color(0.12, 0.08, 0.05, 0.28))
	draw_rect(Rect2(paper_left, paper_top, paper_w, 2.5), Color(0.08, 0.05, 0.03, 0.34))

	# 7. Bottom horizontal wooden weight rod (scroll rolled open downward).
	_draw_horizontal_roller(
		Rect2(paper_left - 6.0, paper_bottom - 2.0, paper_w + 12.0, bottom_rod_h),
		10.0,
		false
	)

	# 8. Top Naruto-style horizontal crimson-lacquered sage scroll cylinder with brass jikusaki caps!
	_draw_horizontal_roller(
		Rect2(paper_left - 4.0, roller_top, paper_w + 8.0, roller_h),
		cap_w,
		true
	)


func _draw_parchment(rect: Rect2) -> void:
	var strips: int = 8
	var strip_h: float = rect.size.y / float(strips)
	for i: int in range(strips):
		var frac: float = float(i) / float(maxi(strips - 1, 1))
		var col: Color = PARCHMENT_TOP.lerp(PARCHMENT_BOTTOM, frac)
		draw_rect(Rect2(rect.position.x, rect.position.y + float(i) * strip_h, rect.size.x, strip_h + 0.5), col)
	# Subtle washi edge vignette along left/right edges.
	draw_rect(Rect2(rect.position.x, rect.position.y, 8.0, rect.size.y), Color(0.55, 0.44, 0.28, 0.14))
	draw_rect(Rect2(rect.end.x - 8.0, rect.position.y, 8.0, rect.size.y), Color(0.55, 0.44, 0.28, 0.14))
	# Faint horizontal washi fiber lines.
	for i: int in range(5):
		var fy: float = rect.position.y + 14.0 + float(i) * (rect.size.y - 24.0) / 4.0
		draw_line(
			Vector2(rect.position.x + 8.0, fy),
			Vector2(rect.end.x - 8.0, fy),
			Color(0.50, 0.39, 0.24, 0.08),
			1.0
		)
	# Crisp outer parchment outline.
	draw_rect(rect, INK_BORDER, false, 1.5)


func _draw_scroll_edge_frame(rect: Rect2) -> void:
	var inner := rect.grow(-4.0)
	var is_active: bool = _active_word != null and _active_remaining > 0.0
	if is_active:
		var pulse: float = 0.72 + 0.28 * sin(_pulse_time * (8.0 if _active_empowered else 4.5))
		var aura_alpha: float = (0.30 if _active_empowered else 0.18) * pulse + _word_flash * 0.28
		var aura_col := Color(_nature_color.r, _nature_color.g, _nature_color.b, clampf(aura_alpha, 0.0, 0.55))
		# Nature ink-wash glow hugging the scroll's inner edges.
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 7.0), aura_col)
		draw_rect(Rect2(rect.position.x, rect.end.y - 38.0, rect.size.x, 38.0), Color(aura_col.r, aura_col.g, aura_col.b, aura_col.a * 0.65))
		draw_rect(Rect2(rect.position.x, rect.position.y, 9.0, rect.size.y), aura_col)
		draw_rect(Rect2(rect.end.x - 9.0, rect.position.y, 9.0, rect.size.y), aura_col)

	# Traditional double vermilion & sumi-e rule framing the open parchment.
	draw_rect(inner, Color(0.68, 0.19, 0.15, 0.45), false, 1.0)
	draw_rect(inner.grow(-2.0), Color(0.14, 0.10, 0.08, 0.35), false, 1.0)

	# Corner brush-stroke brackets in sumi-e ink.
	var c_len: float = 9.0
	var corners: Array[Vector2] = [
		inner.position,
		Vector2(inner.end.x, inner.position.y),
		Vector2(inner.position.x, inner.end.y),
		inner.end,
	]
	var dirs: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i: int in range(4):
		var c: Vector2 = corners[i]
		var d: Vector2 = dirs[i]
		draw_line(c, c + Vector2(d.x * c_len, 0.0), INK_BLACK, 2.0)
		draw_line(c, c + Vector2(0.0, d.y * c_len), INK_BLACK, 2.0)


func _draw_jutsu_slots(area: Rect2) -> void:
	var slot_w: float = area.size.x / float(TOTAL_SLOTS)
	for i: int in range(TOTAL_SLOTS):
		var slot_rect := Rect2(area.position.x + float(i) * slot_w, area.position.y, slot_w, area.size.y)
		# Delicate vertical sumi-e divider stroke between slots.
		if i > 0:
			var dx: float = slot_rect.position.x
			draw_line(
				Vector2(dx, area.position.y + 6.0),
				Vector2(dx, area.end.y - 6.0),
				Color(0.16, 0.12, 0.09, 0.24),
				1.2
			)

		var jutsu: JutsuDef = _jutsu_slots[i] if i < _jutsu_slots.size() else null
		if jutsu == null:
			_draw_sealed_slot(slot_rect)
			continue

		var cost: float = jutsu.cost_at(_jutsu_rank)
		var affordable: bool = _current_chakra + 0.001 >= cost
		var flash: float = _slot_flash[i]

		# Cast ink-ring flash on parchment.
		if flash > 0.0:
			var center: Vector2 = slot_rect.get_center() + Vector2(0.0, -4.0)
			var ring_r: float = lerpf(16.0, 36.0, 1.0 - flash)
			draw_arc(center, ring_r, 0.0, TAU, 28, Color(_nature_color.r, _nature_color.g, _nature_color.b, flash * 0.85), 3.0)
			draw_circle(center, ring_r * 0.72, Color(_nature_color.r, _nature_color.g, _nature_color.b, flash * 0.22))

		# Sumi-e black ink icon centered in the upper 72% of the slot.
		var icon_size: float = minf(slot_rect.size.x - 16.0, slot_rect.size.y - 20.0)
		var icon_pos := Vector2(
			slot_rect.position.x + (slot_rect.size.x - icon_size) * 0.5,
			slot_rect.position.y + 4.0
		)
		var icon_rect := Rect2(icon_pos, Vector2(icon_size, icon_size))
		var icon_tex: Texture2D = jutsu.icon if jutsu.icon != null else SEAL_ICON
		var tint: Color = Color(1.0, 1.0, 1.0, 1.0) if affordable else Color(0.45, 0.43, 0.40, 0.38)
		if icon_tex != null:
			draw_texture_rect(icon_tex, icon_rect, false, tint)

		# Traditional vermilion red hanko seal badge for the static button prompt (top-left of slot).
		var prompt: String = ACTIVE_SLOT_PROMPTS[i] if i < ACTIVE_SLOT_PROMPTS.size() else ""
		if not prompt.is_empty():
			var stamp_rect := Rect2(slot_rect.position.x + 4.0, slot_rect.position.y + 1.0, 36.0, 16.0)
			var stamp_col: Color = HANKO_RED if affordable else Color(0.48, 0.24, 0.22, 0.55)
			draw_rect(stamp_rect, stamp_col)
			draw_rect(stamp_rect, Color(0.96, 0.90, 0.80, 0.65), false, 1.0)
			draw_string(
				_label_font,
				Vector2(stamp_rect.position.x + 2.0, stamp_rect.position.y + 12.0),
				prompt,
				HORIZONTAL_ALIGNMENT_CENTER,
				stamp_rect.size.x - 4.0,
				10,
				Color(0.98, 0.95, 0.88, 1.0)
			)

		# Chakra cost in ink calligraphy (top-right of slot).
		var cost_col: Color = INK_BLACK if affordable else HANKO_RED
		draw_string(
			_ink_font,
			Vector2(slot_rect.end.x - 28.0, slot_rect.position.y + 13.0),
			"%d" % roundi(cost),
			HORIZONTAL_ALIGNMENT_RIGHT,
			24.0,
			12,
			cost_col
		)

		# Short jutsu ink caption beneath the icon (shrink slightly for longer 2-word names instead of truncating).
		var short_name: String = jutsu.display_name
		var caption_size: int = 10 if short_name.length() > 11 else 12
		draw_string(
			_ink_font,
			Vector2(slot_rect.position.x + 2.0, slot_rect.end.y - 3.0),
			short_name,
			HORIZONTAL_ALIGNMENT_CENTER,
			slot_rect.size.x - 4.0,
			caption_size,
			INK_BLACK if affordable else Color(0.28, 0.24, 0.20, 0.50)
		)


func _draw_sealed_slot(slot_rect: Rect2) -> void:
	var icon_size: float = minf(slot_rect.size.x - 26.0, slot_rect.size.y - 26.0)
	var icon_pos := Vector2(
		slot_rect.position.x + (slot_rect.size.x - icon_size) * 0.5,
		slot_rect.position.y + (slot_rect.size.y - icon_size) * 0.5 - 4.0
	)
	if SEAL_ICON != null:
		draw_texture_rect(SEAL_ICON, Rect2(icon_pos, Vector2(icon_size, icon_size)), false, Color(0.18, 0.14, 0.11, 0.24))
	draw_string(
		_ink_font,
		Vector2(slot_rect.position.x + 2.0, slot_rect.end.y - 3.0),
		"封",
		HORIZONTAL_ALIGNMENT_CENTER,
		slot_rect.size.x - 4.0,
		11,
		Color(0.22, 0.17, 0.13, 0.36)
	)


func _draw_chakra_word_edge(paper_rect: Rect2, word_band: Rect2) -> void:
	# Side-edge vertical ink dots / calligraphic trim framing the 4 jutsu icons.
	var dot_col: Color = _nature_color.darkened(0.25) if (_active_word != null and _active_remaining > 0.0) else Color(0.15, 0.11, 0.08, 0.45)
	for side_x: float in [paper_rect.position.x + 9.0, paper_rect.end.x - 9.0]:
		draw_line(
			Vector2(side_x, paper_rect.position.y + 16.0),
			Vector2(side_x, word_band.position.y - 6.0),
			Color(dot_col.r, dot_col.g, dot_col.b, 0.38),
			1.2
		)
		draw_circle(Vector2(side_x, paper_rect.position.y + 16.0), 2.0, dot_col)
		draw_circle(Vector2(side_x, word_band.position.y - 6.0), 2.0, dot_col)

	# Tapered horizontal sumi-e brush-stroke divider separating the jutsu icons from the edge calligraphy.
	var div_y: float = word_band.position.y
	draw_line(
		Vector2(word_band.position.x + 4.0, div_y),
		Vector2(word_band.end.x - 4.0, div_y),
		Color(0.14, 0.10, 0.08, 0.55),
		1.5
	)
	draw_line(
		Vector2(word_band.position.x + 24.0, div_y + 2.0),
		Vector2(word_band.end.x - 24.0, div_y + 2.0),
		Color(0.14, 0.10, 0.08, 0.24),
		1.0
	)

	var display_word: ChakraWordDef = _active_word
	if display_word == null and not _available_words.is_empty():
		display_word = _available_words[0]
	if display_word == null:
		return

	var is_active: bool = _active_word != null and _active_remaining > 0.0
	var primary_ink: Color = INK_BLACK
	var accent_ink: Color = _nature_color.darkened(0.32) if is_active else INK_SOFT

	# Left side of scroll edge: Japanese kanji calligraphy + Chakra Word name in sumi-e ink.
	var title_text: String = "%s  %s" % [display_word.ink_title, display_word.display_name.to_upper()]
	draw_string(
		_ink_font,
		Vector2(word_band.position.x + 6.0, word_band.position.y + 15.0),
		title_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		word_band.size.x * 0.62,
		12,
		primary_ink
	)

	# Right side of scroll edge: Directional hand-sign recipe (or active timer + EMPOWERED hanko stamp!).
	if is_active:
		var badge_text: String = "極 EMPOWERED  %.1fs" % _active_remaining if _active_empowered else "ACTIVE  %.1fs" % _active_remaining
		var pill_w: float = 132.0 if _active_empowered else 88.0
		var pill_rect := Rect2(word_band.end.x - pill_w - 4.0, word_band.position.y + 3.0, pill_w, 16.0)
		var pill_col: Color = HANKO_RED if _active_empowered else _nature_color.darkened(0.35)
		draw_rect(pill_rect, pill_col)
		draw_string(
			_label_font,
			Vector2(pill_rect.position.x + 2.0, pill_rect.position.y + 12.0),
			badge_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			pill_rect.size.x - 4.0,
			10,
			Color(0.99, 0.96, 0.90, 1.0)
		)
	else:
		var recipe_str: String = "RT: %s" % _format_signs(display_word.recipe)
		if display_word.has_twin_recipe():
			recipe_str += "  ·  LT+RT: %s" % _format_signs(display_word.twin_recipe)
		draw_string(
			_ink_font,
			Vector2(word_band.position.x + word_band.size.x * 0.42, word_band.position.y + 15.0),
			recipe_str,
			HORIZONTAL_ALIGNMENT_RIGHT,
			word_band.size.x * 0.56,
			11,
			accent_ink
		)

	# Bottom-most edge strip: either active nature ink countdown stroke or short buff whisper.
	if is_active:
		var ratio: float = clampf(_active_remaining / maxf(_active_duration, 0.01), 0.0, 1.0)
		var bar_rect := Rect2(word_band.position.x + 6.0, word_band.end.y - 9.0, word_band.size.x - 12.0, 5.0)
		draw_rect(bar_rect, Color(0.16, 0.12, 0.09, 0.22))
		var fill_col: Color = _nature_color.lerp(HANKO_RED, 0.25 if _active_empowered else 0.0)
		draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), fill_col)
	else:
		draw_string(
			_label_font,
			Vector2(word_band.position.x + 6.0, word_band.end.y - 5.0),
			display_word.description,
			HORIZONTAL_ALIGNMENT_LEFT,
			word_band.size.x - 12.0,
			10,
			Color(0.24, 0.19, 0.15, 0.72)
		)


func _draw_horizontal_roller(body: Rect2, cap_w: float, is_top_cylinder: bool) -> void:
	# Drop shadow beneath cylinder.
	draw_rect(Rect2(body.position + Vector2(2.0, 3.0), body.size), Color(0.02, 0.02, 0.04, 0.40))

	# Protruding brass/gold jikusaki end caps on both left and right ends.
	var cap_h: float = body.size.y * (0.86 if is_top_cylinder else 0.80)
	var cap_y: float = body.position.y + (body.size.y - cap_h) * 0.5
	var left_cap := Rect2(body.position.x - cap_w + 2.0, cap_y, cap_w, cap_h)
	var right_cap := Rect2(body.end.x - 2.0, cap_y, cap_w, cap_h)
	for cap: Rect2 in [left_cap, right_cap]:
		draw_rect(cap, BRASS_DARK)
		draw_rect(Rect2(cap.position.x + 1.0, cap.position.y + 1.0, cap.size.x - 2.0, cap.size.y * 0.55), BRASS_MID)
		draw_rect(Rect2(cap.position.x + 2.0, cap.position.y + 2.0, cap.size.x - 4.0, cap.size.y * 0.22), BRASS_LIGHT)
		draw_rect(cap, INK_BLACK, false, 1.2)

	# Main horizontal crimson-lacquered wood cylinder body (3-band cylindrical shading).
	var dark_col: Color = LACQUER_DARK if is_top_cylinder else Color(0.24, 0.16, 0.11, 1.0)
	var mid_col: Color = LACQUER_MID if is_top_cylinder else Color(0.42, 0.28, 0.19, 1.0)
	var hi_col: Color = LACQUER_HIGHLIGHT if is_top_cylinder else Color(0.62, 0.44, 0.30, 1.0)

	draw_rect(body, dark_col)
	draw_rect(Rect2(body.position.x, body.position.y + 1.0, body.size.x, body.size.y * 0.62), mid_col)
	draw_rect(Rect2(body.position.x + 2.0, body.position.y + 2.5, body.size.x - 4.0, body.size.y * 0.22), hi_col)

	# Decorative dark-gold tie bands near the cylinder ends (iconic sage scroll binding).
	if is_top_cylinder:
		for band_x: float in [body.position.x + 10.0, body.end.x - 16.0]:
			draw_rect(Rect2(band_x, body.position.y, 6.0, body.size.y), BRASS_DARK)
			draw_rect(Rect2(band_x + 1.0, body.position.y + 2.0, 4.0, body.size.y * 0.35), BRASS_LIGHT)
		# Small dark cord tie accent at center of top cylinder.
		var cx: float = body.position.x + body.size.x * 0.5
		draw_rect(Rect2(cx - 5.0, body.position.y, 10.0, body.size.y), Color(0.14, 0.10, 0.08, 0.90))
		draw_rect(Rect2(cx - 2.0, body.position.y + 2.0, 4.0, body.size.y * 0.35), BRASS_MID)

	draw_rect(body, INK_BLACK, false, 1.4)


static func _format_signs(signs: Array[int]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for s: int in signs:
		parts.append(SIGN_GLYPHS[s] if s >= 0 and s < SIGN_GLYPHS.size() else "?")
	return " ".join(parts)
