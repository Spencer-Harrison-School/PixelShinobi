class_name JutsuCast
extends RefCounted
## A jutsu being cast: what, how strong, which nature, and where. Built after JutsuMatcher
## matches and ChakraBar pays; JutsuSpawner turns it into nodes. Runtime only, never saved.

var jutsu: JutsuDef
## 1-based.
var rank: int = 1
var nature: Nature
## The caster's active seal scrolls.
var seals: Array[ScrollDef] = []
## World-space aim direction on the ground plane (normalized).
var aim: Vector3 = Vector3.FORWARD
var origin: Vector3 = Vector3.ZERO
var caster: Node3D
## Active woven enhancement word at cast time (optional).
var chakra_word: ChakraWordDef
var chakra_word_empowered: bool = false
## One attack instance per cast (docs/tech/combat-model.md §2).
var attack_id: int = 0
## Power words consumed by this cast (T-084 / T-086).
var power_words: Array[ChakraWordDef] = []
var power_damage_multiplier: float = 1.0
var power_range_multiplier: float = 1.0


static func create(p_jutsu: JutsuDef, p_nature: Nature, p_rank: int = 1) -> JutsuCast:
	var c := JutsuCast.new()
	c.jutsu = p_jutsu
	c.nature = p_nature
	c.rank = p_rank
	c.attack_id = Hit.next_attack_id()
	return c


## Stores the power words used up by this cast and computes combined damage/range scales.
func apply_power_words(words: Array[ChakraWordDef], max_cap: float = 2.0) -> void:
	power_words = words.duplicate()
	var mults: Dictionary = ChakraWordState.compute_multipliers(power_words, max_cap)
	power_damage_multiplier = float(mults.get("damage", 1.0))
	power_range_multiplier = float(mults.get("range", 1.0))


## Damage multiplier from consumed power words (e.g. Might). Shapes read this without word-specific code.
func damage_scale() -> float:
	if not power_words.is_empty() and is_equal_approx(power_damage_multiplier, 1.0):
		return float(ChakraWordState.compute_multipliers(power_words).get("damage", 1.0))
	return maxf(0.0, power_damage_multiplier)


## Range/radius/width/length multiplier from consumed power words (e.g. Reach).
func range_scale() -> float:
	if not power_words.is_empty() and is_equal_approx(power_range_multiplier, 1.0):
		return float(ChakraWordState.compute_multipliers(power_words).get("range", 1.0))
	return maxf(0.0, power_range_multiplier)


func scaled_damage(base_damage: float) -> float:
	return base_damage * damage_scale()


func scaled_range(base_range: float) -> float:
	return base_range * range_scale()


## Builds a Jutsu-class hit carrying this cast's attack_id and power-word damage scaling.
func make_hit(base_damage: float, knockback: Vector3 = Vector3.ZERO,
		statuses: Array[Dictionary] = [], position: Vector3 = Vector3.ZERO) -> Dictionary:
	var elem: Element.Kind = nature.element if nature != null else Element.Kind.NONE
	return Hit.make(scaled_damage(base_damage), knockback, statuses, caster, elem, position,
		Hit.HitClass.JUTSU, attack_id)


func stats() -> JutsuRank:
	return jutsu.rank_stats(rank) if jutsu else null


func cost() -> float:
	return jutsu.cost_at(rank) if jutsu else 0.0
