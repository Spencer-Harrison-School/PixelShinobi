class_name StickView
extends Control
## Debug view of one analog stick:
## - the live raw position, with a fading trail;
## - rings for the deadzone and the inner/outer flick thresholds, in raw stick space;
## - the four snap sectors, with the ambiguous diagonals shaded red;
## - a flash on each flick (green sector when accepted, red line at the peak angle when rejected).

const BG := Color("161a26")
const INNER_COLOR := Color("5fb8ff")
const OUTER_COLOR := Color("ffcc33")
const OK_COLOR := Color(0.35, 1.0, 0.55)
const BAD_COLOR := Color(1.0, 0.35, 0.35)

var title: String = ""
var raw: Vector2 = Vector2.ZERO
var deadzone: float = 0.15
var inner: float = 0.3
var outer: float = 0.8
var tolerance_deg: float = 30.0
## True while this hand is part of the active weave.
var active: bool = false

var _trail: Array[Vector2] = []
var _flash_sign: int = -1
var _flash_ok: bool = true
var _flash_angle: float = 0.0
var _flash_t: float = 0.0


func push_sample(v: Vector2) -> void:
	raw = v
	_trail.append(v)
	if _trail.size() > 45:
		_trail.pop_front()


func flash(event: Dictionary) -> void:
	_flash_sign = event["sign"]
	_flash_ok = event["accepted"]
	_flash_angle = event["angle"]
	_flash_t = 0.6


func _process(delta: float) -> void:
	_flash_t = maxf(0.0, _flash_t - delta)
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5 + Vector2(0.0, 14.0) # leave room for the title above
	var r: float = minf(size.x, size.y) * 0.5 - 34.0
	draw_circle(c, r, BG)
	for s in 4:
		_wedge(c, r, s * 90.0 - tolerance_deg, s * 90.0 + tolerance_deg, Color(0.37, 0.72, 1.0, 0.06))
		_wedge(c, r, s * 90.0 + tolerance_deg, s * 90.0 + 90.0 - tolerance_deg, Color(1.0, 0.3, 0.3, 0.07))
	if _flash_t > 0.0 and _flash_sign >= 0:
		var alpha: float = minf(1.0, _flash_t * 1.6)
		if _flash_ok:
			_wedge(c, r, _flash_sign * 90.0 - tolerance_deg, _flash_sign * 90.0 + tolerance_deg, Color(OK_COLOR, 0.45 * alpha))
		else:
			draw_line(c, c + _dir(_flash_angle) * r, Color(BAD_COLOR, alpha), 4.0)
	_ring(c, r * deadzone, Color(1, 1, 1, 0.3))
	_ring(c, r * (deadzone + (1.0 - deadzone) * inner), INNER_COLOR)
	_ring(c, r * (deadzone + (1.0 - deadzone) * outer), OUTER_COLOR)
	draw_arc(c, r, 0.0, TAU, 72, Color(1, 1, 1, 0.55), 2.0)
	for i in range(1, _trail.size()):
		var a: float = float(i) / _trail.size()
		draw_line(c + _trail[i - 1] * r, c + _trail[i] * r, Color(1, 1, 1, a * 0.7), 2.0)
	draw_circle(c + raw * r, 9.0, Color.WHITE if active else Color(0.65, 0.68, 0.78))
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(6, 18), "%s   raw |%.2f|" % [title, raw.length()], HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
		Color.WHITE if active else Color(0.7, 0.72, 0.8))
	for s in 4:
		draw_string(font, c + _dir(s * 90.0) * (r + 12.0) + Vector2(-10, 6), Sign.name_of(s).substr(0, 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6))


## Unit vector for an angle in degrees clockwise from UP (screen space, Y down).
func _dir(angle_deg: float) -> Vector2:
	var a: float = deg_to_rad(angle_deg)
	return Vector2(sin(a), -cos(a))


func _wedge(c: Vector2, r: float, a0: float, a1: float, color: Color) -> void:
	var pts := PackedVector2Array([c])
	var steps: int = 12
	for i in steps + 1:
		pts.append(c + _dir(lerpf(a0, a1, float(i) / steps)) * r)
	draw_colored_polygon(pts, color)


func _ring(c: Vector2, radius: float, color: Color) -> void:
	draw_arc(c, radius, 0.0, TAU, 64, color, 1.5)
