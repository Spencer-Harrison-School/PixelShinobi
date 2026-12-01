class_name EnhancementDef
extends Resource
## Data definition for a nature's enhancement (T-085, docs/tech/combat-model.md §4).
## Nature-specific tickets (T-088, T-089, T-090) plug in a behaviour script and can subclass
## this resource for nature-specific exported tuning fields.

@export var stack_id: StringName = &""
@export var pip_color: Color = Color.WHITE
@export_range(0.1, 30.0, 0.1) var decay_time: float = 4.0
## Script extending EnhancementBehaviour that implements this enhancement's hooks.
@export var behaviour_script: Script


func is_valid() -> bool:
	return stack_id != &"" and is_finite(decay_time) and decay_time > 0.0


func instantiate_behaviour() -> EnhancementBehaviour:
	if behaviour_script != null and behaviour_script.can_instantiate():
		var instance: Variant = behaviour_script.new()
		if instance is EnhancementBehaviour:
			return instance as EnhancementBehaviour
	return EnhancementBehaviour.new()
