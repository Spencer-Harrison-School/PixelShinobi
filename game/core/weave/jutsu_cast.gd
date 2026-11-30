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
## Power words consumed by this cast (T-084; applied by jutsu scenes in T-086).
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


func stats() -> JutsuRank:
	return jutsu.rank_stats(rank) if jutsu else null


func cost() -> float:
	return jutsu.cost_at(rank) if jutsu else 0.0
