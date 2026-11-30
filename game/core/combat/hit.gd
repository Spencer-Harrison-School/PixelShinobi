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
##   hit_class  HitClass         direct, jutsu or after-effect (docs/tech/combat-model.md §2)
##   attack_id  int              one id per swing, throw, spin or cast (0 = none)
##
## Optional enhancement keys, set by the attacker while an enhancement is active (T-085):
##   stack        StringName     the stack id to add on an enhancement hit
##   stack_decay  float          seconds before an enemy's stacks drop off
##   stack_color  Color          pip color

enum Reaction { STUN, STAGGER, FLYBACK, POP_UP, KNOCKDOWN }

## Direct: taijutsu, tool links, throws, spins. Jutsu: a jutsu's contact hits.
## After-effect: anything a hit causes (explosions, ticks, chains, spreads, ground patches);
## it never adds stacks or triggers enhancement effects.
enum HitClass { DIRECT, JUTSU, AFTER_EFFECT }

## Authored melee reaction and signed horizontal travel in meters.
const REACTION := "reaction"
const TRANSLATION := "translation"

const DAMAGE := "damage"
const KNOCKBACK := "knockback"
const STATUS := "status"
const SOURCE := "source"
const ELEMENT := "element"
const POSITION := "position"
const HIT_CLASS := "hit_class"
const ATTACK_ID := "attack_id"
const STACK := "stack"
const STACK_DECAY := "stack_decay"
const STACK_COLOR := "stack_color"

static var _last_attack_id: int = 0


static func make(damage: float, knockback: Vector3 = Vector3.ZERO,
		statuses: Array[Dictionary] = [], source: Node = null,
		element: Element.Kind = Element.Kind.NONE, position: Vector3 = Vector3.ZERO,
		hit_class: HitClass = HitClass.DIRECT, attack_id: int = 0) -> Dictionary:
	return {
		DAMAGE: damage,
		KNOCKBACK: knockback,
		STATUS: statuses,
		SOURCE: source,
		ELEMENT: element,
		POSITION: position,
		HIT_CLASS: hit_class,
		ATTACK_ID: attack_id,
	}


## A fresh attack instance id. Call once per swing, throw, spin or jutsu cast.
static func next_attack_id() -> int:
	_last_attack_id += 1
	return _last_attack_id


static func damage_of(hit: Dictionary) -> float:
	return float(hit.get(DAMAGE, 0.0))


static func knockback_of(hit: Dictionary) -> Vector3:
	return hit.get(KNOCKBACK, Vector3.ZERO)


static func statuses_of(hit: Dictionary) -> Array:
	return hit.get(STATUS, [])


static func class_of(hit: Dictionary) -> HitClass:
	return int(hit.get(HIT_CLASS, HitClass.DIRECT)) as HitClass


static func attack_id_of(hit: Dictionary) -> int:
	return int(hit.get(ATTACK_ID, 0))


## Whether this hit can count as an enhancement hit at all (steps 3–4 of resolution).
static func feeds_enhancements(hit: Dictionary) -> bool:
	return class_of(hit) != HitClass.AFTER_EFFECT


## Returns a copy of `hit` marked as an after-effect, for anything this hit causes.
static func as_after_effect(hit: Dictionary) -> Dictionary:
	var out: Dictionary = hit.duplicate()
	out[HIT_CLASS] = HitClass.AFTER_EFFECT
	out.erase(STACK)
	return out

## Optional presentation metadata. Combat outcomes never depend on these fields.
const DIRECTION := "strike_direction"
const STRENGTH := "impact_strength"
const CONTACT_FAMILY := "contact_family"
