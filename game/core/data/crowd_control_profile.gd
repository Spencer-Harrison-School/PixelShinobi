class_name CrowdControlProfile
extends Resource
## How stuns and traps land on each enemy tier (docs/tech/combat-model.md §3). The tier comes
## from EnemyDef.reaction_resistance.

## Weak enemies take full duration and get no immunity.
@export_range(0.0, 2.0, 0.05) var weak_duration_scale: float = 1.0
## Elites take shortened crowd control, then ignore new crowd control for a while.
@export_range(0.0, 2.0, 0.05) var elite_duration_scale: float = 0.5
@export_range(0.0, 20.0, 0.1) var elite_immunity_time: float = 4.0
## Bosses ignore stuns and traps (they shake instead). A break meter is a later idea.
@export var boss_immune: bool = true


func duration_scale(tier: EnemyDef.ReactionResistance) -> float:
	match tier:
		EnemyDef.ReactionResistance.ELITE:
			return elite_duration_scale
		EnemyDef.ReactionResistance.BOSS:
			return 0.0 if boss_immune else 1.0
	return weak_duration_scale


func immunity_time(tier: EnemyDef.ReactionResistance) -> float:
	return elite_immunity_time if tier == EnemyDef.ReactionResistance.ELITE else 0.0


func is_immune(tier: EnemyDef.ReactionResistance) -> bool:
	return tier == EnemyDef.ReactionResistance.BOSS and boss_immune
