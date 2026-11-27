class_name SignTrail
extends Control
## Draws the signs woven so far as big arrows, one row per hand.

var right: Array[int] = []
var left: Array[int] = []
var twin: bool = false
var weaving: bool = false


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("10131c"))
	var font: Font = ThemeDB.fallback_font
	var row_h: float = size.y * 0.5
	var color := Color.WHITE if weaving else Color(0.55, 0.58, 0.68)
	_row(font, "LEFT", left, row_h * 0.5, row_h, Color(color, 1.0 if twin else 0.35))
	_row(font, "RIGHT", right, row_h * 1.5, row_h, color)


func _row(font: Font, label: String, signs: Array[int], cy: float, row_h: float, color: Color) -> void:
	draw_string(font, Vector2(10, cy + 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
	var arrow_size: float = minf(row_h * 0.7, 64.0)
	for i in signs.size():
		_arrow(Vector2(90.0 + i * (arrow_size + 14.0) + arrow_size * 0.5, cy), signs[i], arrow_size, color)


func _arrow(center: Vector2, sign_value: int, s: float, color: Color) -> void:
	# An upward arrow, rotated to the sign's direction.
	var pts := PackedVector2Array([
		Vector2(0, -0.5), Vector2(0.42, -0.02), Vector2(0.16, -0.02), Vector2(0.16, 0.5),
		Vector2(-0.16, 0.5), Vector2(-0.16, -0.02), Vector2(-0.42, -0.02)])
	var rot: float = deg_to_rad(Sign.angle_of(sign_value))
	for i in pts.size():
		pts[i] = center + pts[i].rotated(rot) * s
	draw_colored_polygon(pts, color)
