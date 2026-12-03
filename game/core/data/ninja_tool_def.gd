class_name NinjaToolDef
extends Resource
## Shared, read-only tool tuning. Moves use the existing authored attack phases.

enum BAction { THROW, TWIN_SPIN }

@export var id: StringName
@export var display_name: String
@export var link_move: TaijutsuMove
## T-108: optional multi-hit Y combo (e.g. Sword 3-hit double-sword combo). Falls back to `link_move`.
@export var link_combo: Array[TaijutsuMove] = []
@export var b_move: TaijutsuMove
@export var b_action: BAction = BAction.THROW
@export_range(1, 32) var ammo_count: int = 3
@export var recharge_time: float = 3.5

@export_group("Tool Cohesion (T-108)")
## Kunai: always trail a WireRope; Y yanks stuck enemies into melee range.
@export var kunai_wire_pull: bool = false
@export var kunai_pull_melee_distance: float = 1.35
## Shuriken: Y throws up to `link_fan_count` projectiles in a fan spread instead of melee.
@export_range(0, 12) var link_fan_count: int = 0
@export var link_fan_spread_degrees: float = 52.0
## Giant shuriken: holding Y holds a 45-deg frontal spinning AoE until released.
@export var link_hold_spin: bool = false
@export var link_hold_clip: StringName = &""
@export var link_hold_rehit_interval: float = 0.22
@export var link_hold_spin_speed: float = 28.0
## Active hold time in actor seconds; attack-speed buffs never extend or shorten it.
@export var link_hold_max_duration: float = 2.0
## WireRope slack for taut wire physics (smaller = tighter).
@export_range(0.005, 0.25, 0.005) var wire_slack: float = 0.015
## Pieces whose `Tip` sockets trace ink-black + white-outline slash trails during attacks.
@export var blade_trail_pieces: Array[StringName] = []
@export var blade_trail_width: float = 0.35
@export var blade_trail_lifetime: float = 0.14

@export_group("Projectile")
@export var projectile_scene: PackedScene
@export var projectile_mesh: Mesh
@export var projectile_speed: float = 15.0
@export var projectile_lifetime: float = 0.65
@export var projectile_damage: float = 5.0
@export var projectile_chakra_flow: float = 5.0
@export var projectile_reaction: Hit.Reaction = Hit.Reaction.STUN
## T-120: total angle (degrees) of the cone, centered on the requested throw direction, in
## which a throw snaps fully onto an enemy. Narrow on purpose: the player must aim near them.
## 0 turns the snap off for this tool.
@export_range(0.0, 180.0, 1.0) var throw_snap_cone_degrees: float = 60.0
## T-120: farthest snap target (meters, center to center). 0 derives it from the flight:
## projectile_speed * projectile_lifetime.
@export var throw_snap_range: float = 0.0
@export var projectile_hit_sound: AudioStream
@export var projectile_height: float = 0.9
## Separate swept volumes: generous enemy contact, precise world collision (T-065).
@export var enemy_radius: float = 0.3
@export var world_radius: float = 0.06
@export var pickup_radius: float = 0.5
@export var pickup_pull_radius: float = 1.15
@export var pickup_pull_speed: float = 5.0
@export var floor_height: float = 0.12
@export var fall_speed: float = 5.0

@export_group("Wire flight")
@export var wire_enabled: bool = false
## Radians per second at full right-stick tilt; steering never snaps the heading.
@export var wire_turn_rate: float = 2.8
@export var flight_drag: float = 0.45
@export var minimum_flight_speed: float = 0.8
@export var return_speed: float = 14.0
@export var projectile_rehit_interval: float = 0.35

@export_group("Twin spin")
@export var spin_dash_fraction: float = 0.5
@export var spin_radius: float = 1.5
@export var spin_height: float = 0.9
@export var spin_rehit_interval: float = 0.2


## T-120: the snap search range for this tool's throws (meters).
func throw_snap_reach() -> float:
	return throw_snap_range if throw_snap_range > 0.0 else maxf(0.0, projectile_speed * projectile_lifetime)


## T-120: true for moves that release thrown projectiles: a THROW B move, or a fan Y link.
func is_throw_move(move: TaijutsuMove) -> bool:
	if move == null:
		return false
	if move == b_move:
		return b_action == BAction.THROW and projectile_scene != null
	return move == link_move and link_fan_count > 0 and projectile_scene != null


static func find(tool_id: StringName) -> NinjaToolDef:
	# The picker stores stable ids; new content resolves by its resource filename.
	var path: String = "res://data/tools/%s.tres" % tool_id
	return load(path) as NinjaToolDef if ResourceLoader.exists(path) else null
