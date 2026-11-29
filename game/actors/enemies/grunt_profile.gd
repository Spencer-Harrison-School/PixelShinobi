class_name GruntProfile
extends Resource
## Extra melee/visual tunables; shared enemy stats remain in EnemyDef.

@export var lunge_distance: float = 2.4
@export var hit_stun_time: float = 0.18
@export var knockback_drag: float = 18.0
@export var gravity: float = 24.0
@export var separation_radius: float = 1.0
@export var separation_strength: float = 2.0
@export var body_radius: float = 0.35
## T-065: enemy hitboxes are precise. Center-to-center reach of the lunge (two 0.35 m bodies
## touch at 0.7 m), and the half-angle in front of the locked lunge direction it can hit.
@export var hit_radius: float = 0.75
@export var hit_arc_degrees: float = 40.0
@export var windup_lean_degrees: float = 22.0
@export var body_color: Color = Color("6e7b65")
@export var telegraph_color: Color = Color("ffd16a")
@export var attack_color: Color = Color("f28b60")
@export var burn_color: Color = Color("da663a")
@export var soaked_color: Color = Color("629ec0")
