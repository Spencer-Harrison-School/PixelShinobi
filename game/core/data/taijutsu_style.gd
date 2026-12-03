class_name TaijutsuStyle
extends Resource
## Content-only library; shared selector owns routing. Adding a style requires no core changes.
## HEAVY remains a legacy resource value for non-player consumers; player styles contain LIGHT only.
enum ComboInput { LIGHT, HEAVY }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var moves: Array[TaijutsuMove] = []
## Ordered light chain, selected independently of target distance.
@export var chain_idle_timeout: float = 0.8
@export var input_buffer: float = 0.15
@export var context_range: float = 3.5
@export var context_cone_degrees: float = 50.0
@export var history_length: int = 3

@export_group("Aim assist (T-065)")
## Half-angle (degrees) around the requested strike direction that melee assist searches.
@export var assist_cone_degrees: float = 35.0
## Farthest target (meters, center to center) melee assist will turn toward.
@export var assist_range: float = 3.0
## Player strikes lean generous: every hitbox box of this style is scaled by this.
@export var hitbox_scale: float = 1.2

@export_group("Target lock (T-110)")
## Moves with a pressure_reach use this lock instead of the T-065 assist above.
## Total angle (degrees) of the front cone, centered on the requested direction, that reaches
## out to each move's full pressure_reach.
@export_range(0.0, 360.0, 1.0) var lock_cone_degrees: float = 225.0
## Fraction of each move's pressure_reach inside which enemies are selectable in every
## direction, even behind the player.
@export_range(0.0, 1.0, 0.05) var lock_inner_fraction: float = 0.5
## T-120: total angle (degrees) of the front priority cone. Any eligible enemy inside it is
## chosen before any enemy outside it, so the player only turns to the side or behind when
## nobody is in front. 0 turns the priority off (T-110 nearest-wins).
@export_range(0.0, 360.0, 1.0) var lock_front_degrees: float = 90.0
## T-120: how strongly angle from the facing direction counts against distance when ranking
## lock targets: score = distance * (1 + weight * angle / 180 degrees). 0 = nearest wins.
@export_range(0.0, 4.0, 0.05) var lock_facing_weight: float = 1.0

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	var ids: Dictionary[StringName, bool] = {}
	for move: TaijutsuMove in moves:
		if move == null:
			errors.append("Null move")
			continue
		if move.id == &"" or ids.has(move.id):
			errors.append("Missing or duplicate move id: %s" % move.id)
		ids[move.id] = true
		if move.input != ComboInput.LIGHT:
			errors.append("Player chains contain light moves only")
		if move.animation == &"" or move.startup <= 0.0 or move.active <= 0.0 or move.recovery <= 0.0:
			errors.append("Invalid clip/timing: %s" % move.id)
		if move.transition_time < 0.0 or move.transition_time > move.recovery:
			errors.append("Invalid transition: %s" % move.id)
		if move.blend_time < 0.0:
			errors.append("Invalid blend_time: %s" % move.id)
		if move.animation_contact <= 0.0 or move.animation_recovery <= move.animation_contact or move.animation_recovery >= 1.0:
			errors.append("Invalid animation markers: %s" % move.id)
		if move.preferred_distance.x < 0.0 or move.preferred_distance.y < move.preferred_distance.x:
			errors.append("Invalid distance: %s" % move.id)
		if move.pressure_reach < 0.0 or (move.has_pressure() and (move.pressure_width <= 0.0
				or move.pressure_height.y <= move.pressure_height.x or move.pressure_start < 0.0
				or move.pressure_start >= move.pressure_reach)):
			errors.append("Invalid pressure reach: %s" % move.id)
	if moves.is_empty() or not is_finite(chain_idle_timeout) or chain_idle_timeout <= 0.0:
		errors.append("Missing chain or invalid idle timeout")
	return errors
