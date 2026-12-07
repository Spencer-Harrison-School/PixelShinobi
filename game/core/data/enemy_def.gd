class_name EnemyDef
extends Resource
## An enemy type: stats, element and telegraph timings. Timings are in seconds.

enum Archetype { MELEE, RANGED, CASTER }
enum ReactionResistance { WEAK, ELITE, BOSS }
## Presentation intent only. The enemy's gameplay still owns hit shape and travel.
enum AttackIntent { STRIKE, SWEEP, LUNGE, PROJECTILE, AREA }
enum Threat { MINOR, STRONG, SPECIAL, BOSS }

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
@export var attack_intent: AttackIntent = AttackIntent.LUNGE
@export var attack_threat: Threat = Threat.MINOR
## Optional per-attack override; otherwise the intent's presentation supplies the cue.
@export var attack_cue: AudioStream
@export var gathers_chakra: bool = false
@export var chakra_gather_cue: AudioStream

@export_group("Higher rank hooks (inactive)")
## Reserved for ranked variants. Current AI deliberately does not read these fields.
@export_range(0.0, 1.0) var rank_feint_chance: float = 0.0
@export var rank_windup_delay: float = 0.0
@export var rank_timing_variation: float = 0.0
@export_range(0.1, 1.0) var rank_recovery_scale: float = 1.0

@export_group("Low swipe")
## Opt-in height contract. Victims with get_jump_height() can clear a low attack.
@export var attack_clearance_height: float = 0.0
@export var swipe_inner_radius: float = 0.45
@export var swipe_tip_radius: float = 1.8
@export var swipe_arm_radius: float = 0.18
@export var swipe_half_angle: float = 1.15
@export var swipe_height: float = 0.28
@export var swipe_target_radius: float = 0.35
