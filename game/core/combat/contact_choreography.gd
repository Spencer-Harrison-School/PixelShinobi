class_name ContactChoreography
extends RefCounted
## Cosmetic compatibility only. This function never resolves attack outcomes.
static func compatible(incoming: StringName, defending: StringName, overlapping: bool) -> bool:
	return overlapping and incoming == &"hand" and defending == &"hand"

static func side_for(direction: Vector3, facing: Vector3) -> float:
	return -1.0 if facing.cross(direction).y < 0.0 else 1.0
