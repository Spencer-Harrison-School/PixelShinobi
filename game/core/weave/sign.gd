class_name Sign
extends RefCounted
## The four hand signs. They're stick-space directions: UP means the stick pushed away from the
## player (raw joystick Y is negative). Recipes everywhere use these values.

enum { UP, RIGHT, DOWN, LEFT }

const NAMES: PackedStringArray = ["UP", "RIGHT", "DOWN", "LEFT"]


static func name_of(s: int) -> String:
	return NAMES[s] if s >= 0 and s < NAMES.size() else "?"


## Degrees clockwise from UP (UP = 0, RIGHT = 90, DOWN = 180, LEFT = 270).
static func angle_of(s: int) -> float:
	return s * 90.0


## Unit vector in stick/screen space (Y down).
static func direction(s: int) -> Vector2:
	var a: float = deg_to_rad(angle_of(s))
	return Vector2(sin(a), -cos(a))


static func sequence_to_string(signs: Array[int]) -> String:
	var parts: PackedStringArray = []
	for s in signs:
		parts.append(name_of(s))
	return " ".join(parts)
