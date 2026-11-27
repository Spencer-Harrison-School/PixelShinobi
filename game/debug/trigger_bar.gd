class_name TriggerBar
extends Control
## Debug bar for an analog trigger, with its press-threshold line.

var title: String = ""
var value: float = 0.0
var threshold: float = 0.5


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var pressed: bool = value >= threshold
	draw_rect(Rect2(Vector2.ZERO, size), Color("161a26"))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(value, 0.0, 1.0), size.y)),
		Color("ffcc33") if pressed else Color("5a6175"))
	var tx: float = size.x * threshold
	draw_line(Vector2(tx, 0), Vector2(tx, size.y), Color.WHITE, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(8, size.y * 0.5 + 6), "%s  %.2f%s" % [title, value, "  PRESSED" if pressed else ""],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
