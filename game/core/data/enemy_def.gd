class_name EnemyDef
extends Resource
## An enemy type: stats, element and telegraph timings. Timings are in seconds.

enum Archetype { MELEE, RANGED, CASTER }
enum ReactionResistance { WEAK, ELITE, BOSS }

@export var id: StringName
@export var display_name: String
@export var scene: PackedScene
@export var archetype: Archetype = Archetype.MELEE
@export var element: Element.Kind = Element.Kind.NONE
@export var is_elite: bool = false

@export_group("Stats")
@export var max_health: float = 30.0
@export var move_speed: float = 3.5
@export var attack_damage: float = 10.0
@export var attack_range: float = 1.5
## 0 = full knockback, 1 = immune.
@export_range(0.0, 1.0) var knockback_resistance: float = 0.0

@export_range(0.1, 10.0, 0.1, "or_greater") var reaction_mass: float = 1.0
@export var reaction_resistance: ReactionResistance = ReactionResistance.WEAK

@export_group("Telegraph")
## The wind-up, shown in silhouette and color before the attack lands.
@export var telegraph_time: float = 0.6
@export var attack_active_time: float = 0.15
@export var attack_recovery: float = 0.8
