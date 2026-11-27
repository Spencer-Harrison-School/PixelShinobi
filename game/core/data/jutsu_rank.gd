class_name JutsuRank
extends Resource
## One rank's stats for a jutsu. Each shape reads the fields it uses (Bullet: speed; Wall: size
## as width and lifetime as duration). Rank-ups never change the recipe (decision #30).

## Base damage before the nature's damage_multiplier.
@export var damage: float = 10.0
## Shape size in meters (projectile radius, wall width, ...).
@export var size: float = 1.0
## Travel speed in m/s, if the shape moves.
@export var speed: float = 0.0
## How long the shape lasts, in seconds.
@export var lifetime: float = 1.0
## Multiplies JutsuDef.chakra_cost at this rank.
@export var cost_multiplier: float = 1.0
