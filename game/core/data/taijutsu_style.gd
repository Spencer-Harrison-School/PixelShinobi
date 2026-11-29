class_name TaijutsuStyle
extends Resource
## Content-only library; shared selector owns routing. Adding a style requires no core changes.
enum ComboInput { LIGHT, HEAVY }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var moves: Array[TaijutsuMove] = []
@export var input_buffer: float = 0.15
@export var context_range: float = 3.5
@export var context_cone_degrees: float = 50.0
@export var history_length: int = 3

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	var ids: Dictionary[StringName, bool] = {}
	var stances: Array[StringName] = [&"neutral"]
	for move: TaijutsuMove in moves:
		if move == null:
			errors.append("Null move")
			continue
		if move.id == &"" or ids.has(move.id):
			errors.append("Missing or duplicate move id: %s" % move.id)
		ids[move.id] = true
		if not stances.has(move.exit_stance):
			stances.append(move.exit_stance)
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
	for stance: StringName in stances:
		for kind: int in [ComboInput.LIGHT, ComboInput.HEAVY]:
			var found: bool = false
			for move: TaijutsuMove in moves:
				if move != null and move.input == kind and move.entry_stances.has(stance):
					found = true
			if not found:
				errors.append("No %s fallback from %s" % [kind, stance])
	return errors
