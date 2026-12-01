class_name JutsuDef
extends Resource
## A jutsu: a shape plus a fixed hand-sign recipe. The nature supplies the verbs.
## Recipes must be unique across every JutsuDef in data/jutsu/.

enum CastMode { INSTANT, CHANNEL, RUSH }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Sumi-e ink icon displayed on the horizontal sage scroll HUD.
@export var icon: Texture2D
## The shape scene JutsuSpawner instantiates with the JutsuCast. Set in T-006.
@export var shape_scene: PackedScene

@export_group("Cast mode")
## Instant: fires immediately (Water Prison). Channel: walking cast with capped turn rate (Furnace Breath).
## Rush: invulnerable, uncancellable shape-driven dash requiring a target in range (Storm Rush).
@export var cast_mode: CastMode = CastMode.INSTANT
@export_range(0.1, 15.0, 0.1) var channel_duration: float = 3.0
## Maximum facing turn speed in radians/second while channelling.
@export_range(0.1, 20.0, 0.1) var channel_turn_rate: float = 2.2
@export_range(0.0, 1.5, 0.05) var channel_move_scale: float = 0.65
## Target acquisition range (meters) for RUSH casts; scaled by JutsuCast.range_scale().
@export_range(0.5, 30.0, 0.5) var rush_range: float = 8.0

@export_group("Recipe")
## Right-hand signs (Sign.UP / RIGHT / DOWN / LEFT). For a single weave this is the whole recipe.
@export var recipe: Array[int] = []
## Left-hand signs. Only forbidden jutsu (twin weave) have one.
@export var twin_recipe: Array[int] = []

@export_group("Cost and ranks")
@export var chakra_cost: float = 10.0
## Stats per rank; index 0 is rank 1.
@export var ranks: Array[JutsuRank] = []

@export_group("Collision (T-065)")
## Each multiplies the rank's size (radius). Hitting enemies is generous, the environment is
## small so projectiles don't snag on corners, and breakables sit in between.
@export var enemy_hit_scale: float = 1.4
@export var world_hit_scale: float = 0.5
@export var breakable_hit_scale: float = 1.0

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
