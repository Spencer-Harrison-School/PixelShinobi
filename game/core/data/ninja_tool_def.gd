class_name NinjaToolDef
extends Resource
## Shared, read-only tool tuning. Moves use the existing authored attack phases.

enum BAction { THROW, TWIN_SPIN }

@export var id: StringName
@export var display_name: String
@export var link_move: TaijutsuMove
@export var b_move: TaijutsuMove
@export var b_action: BAction = BAction.THROW
@export_range(1, 32) var ammo_count: int = 3
@export var recharge_time: float = 3.5

@export_group("Projectile")
@export var projectile_scene: PackedScene
@export var projectile_mesh: Mesh
@export var projectile_speed: float = 15.0
@export var projectile_lifetime: float = 0.65
@export var projectile_damage: float = 5.0
@export var projectile_chakra_flow: float = 5.0
@export var projectile_reaction: Hit.Reaction = Hit.Reaction.STUN
@export var projectile_height: float = 0.9
## Separate swept volumes: generous enemy contact, precise world collision (T-065).
@export var enemy_radius: float = 0.3
@export var world_radius: float = 0.06
@export var pickup_radius: float = 0.5
@export var pickup_pull_radius: float = 1.15
@export var pickup_pull_speed: float = 5.0
@export var floor_height: float = 0.12
@export var fall_speed: float = 5.0


static func find(tool_id: StringName) -> NinjaToolDef:
	# The picker stores stable ids; new content resolves by its resource filename.
	var path: String = "res://data/tools/%s.tres" % tool_id
	return load(path) as NinjaToolDef if ResourceLoader.exists(path) else null
