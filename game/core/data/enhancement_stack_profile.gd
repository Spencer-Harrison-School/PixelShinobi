class_name EnhancementStackProfile
extends Resource
## Shared enhancement stack rules (docs/tech/combat-model.md §2 and §4). Per-nature rules
## (explosions, chakra, speed) live in the nature's enhancement (T-085).

## Stacks go 1 → max; reaching max pays off and resets to 0.
@export_range(1, 9) var max_stacks: int = 3
## One attack instance gives a given enemy at most one enhancement hit per this many seconds.
@export_range(0.0, 2.0, 0.01) var enhancement_hit_interval: float = 0.25
## All of an enemy's stacks drop off this long after its last gain, unless a hit sets its own.
@export_range(0.1, 30.0, 0.1) var default_decay_time: float = 4.0
