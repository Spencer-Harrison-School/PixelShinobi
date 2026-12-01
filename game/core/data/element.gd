class_name Element
extends RefCounted
## Chakra elements. A player's Nature has one, and so does an enemy (for reactions).
## NONE means the enemy has no element and never reacts.

enum Kind { NONE, FIRE, WATER, LIGHTNING, STONE, GALE }

const NAMES: PackedStringArray = ["None", "Fire", "Water", "Lightning", "Earth", "Wind"]


static func name_of(e: int) -> String:
	return NAMES[e] if e >= 0 and e < NAMES.size() else "?"
