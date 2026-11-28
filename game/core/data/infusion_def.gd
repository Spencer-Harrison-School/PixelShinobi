class_name InfusionDef
extends Resource
## Tunable timed martial infusion; shared by every nature/style.
@export var duration: float = 8.0
@export_range(0.0, 1.0) var effect_strength: float = 0.25
@export var trail_size: float = 0.12
@export var trail_duration: float = 0.10

func is_valid() -> bool:
	return is_finite(duration) and duration > 0.0 and is_finite(effect_strength) and effect_strength > 0.0 and effect_strength <= 1.0
