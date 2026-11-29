class_name Hit
extends RefCounted
## The one hit format every attack sends to `take_hit(hit: Dictionary)`, for taijutsu, jutsu
## and ground effects alike. Use these key constants (plain Strings) instead of literals.
##
##   damage     float            direct damage, already scaled by the nature
##   knockback  Vector3          impulse in m/s (direction * strength), on the ground plane
##   status     Array[Dictionary] statuses to apply; see StatusSet for their fields
##   source     Node or null     who caused it (for chakra flow and kill credit)
##   element    Element.Kind     the attacker's element (for reactions)
##   position   Vector3          where it landed (for on-hit spread/chain and VFX)

enum Reaction { STUN, STAGGER, FLYBACK, POP_UP, KNOCKDOWN }

## Authored melee reaction and signed horizontal travel in meters.
const REACTION := "reaction"
const TRANSLATION := "translation"

const DAMAGE := "damage"
const KNOCKBACK := "knockback"
const STATUS := "status"
const SOURCE := "source"
const ELEMENT := "element"
const POSITION := "position"


static func make(damage: float, knockback: Vector3 = Vector3.ZERO,
		statuses: Array[Dictionary] = [], source: Node = null,
		element: Element.Kind = Element.Kind.NONE, position: Vector3 = Vector3.ZERO) -> Dictionary:
	return {
		DAMAGE: damage,
		KNOCKBACK: knockback,
		STATUS: statuses,
		SOURCE: source,
		ELEMENT: element,
		POSITION: position,
	}


static func damage_of(hit: Dictionary) -> float:
	return float(hit.get(DAMAGE, 0.0))


static func knockback_of(hit: Dictionary) -> Vector3:
	return hit.get(KNOCKBACK, Vector3.ZERO)


static func statuses_of(hit: Dictionary) -> Array:
	return hit.get(STATUS, [])

## Optional presentation metadata. Combat outcomes never depend on these fields.
const DIRECTION := "strike_direction"
const STRENGTH := "impact_strength"
const CONTACT_FAMILY := "contact_family"
