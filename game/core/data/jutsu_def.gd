class_name JutsuDef
extends Resource
## A jutsu: a shape plus a fixed hand-sign recipe. The nature supplies the verbs.
## Recipes must be unique across every JutsuDef in data/jutsu/.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## The shape scene JutsuSpawner instantiates with the JutsuCast. Set in T-006.
@export var shape_scene: PackedScene

@export_group("Recipe")
## Right-hand signs (Sign.UP / RIGHT / DOWN / LEFT). For a single weave this is the whole recipe.
@export var recipe: Array[int] = []
## Left-hand signs. Only forbidden jutsu (twin weave) have one.
@export var twin_recipe: Array[int] = []

@export_group("Cost and ranks")
@export var chakra_cost: float = 10.0
## Stats per rank; index 0 is rank 1.
@export var ranks: Array[JutsuRank] = []

@export_group("Overrides")
## Hand-tuned exceptions per nature: Nature.id -> { Nature field name: value }. NatureVerbs
## applies them on top of the nature's own verbs, for this jutsu only.
@export var nature_overrides: Dictionary[StringName, Dictionary] = {}


func is_forbidden() -> bool:
	return not twin_recipe.is_empty()


func max_rank() -> int:
	return maxi(ranks.size(), 1)


## Stats for a 1-based rank, clamped to the ranks that exist. Null if no ranks are defined.
func rank_stats(rank: int) -> JutsuRank:
	if ranks.is_empty():
		return null
	return ranks[clampi(rank, 1, ranks.size()) - 1]


func cost_at(rank: int) -> float:
	var stats: JutsuRank = rank_stats(rank)
	return chakra_cost * (stats.cost_multiplier if stats else 1.0)

## Optional martial infusion configuration. Shape owns activation through the normal cast pipeline.
@export var infusion: InfusionDef
