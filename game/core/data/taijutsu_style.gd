class_name TaijutsuStyle
extends Resource
## A taijutsu style: the roots of its combo tree. Every style uses the same inputs
## (X X X, X X Y, X Y, hold Y, dash then X); only the moves differ.

enum ComboInput { LIGHT, HEAVY, DASH_LIGHT, CHARGE }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String

@export_group("Roots")
## X from neutral.
@export var root_light: TaijutsuMove
## Y tapped from neutral. Optional: null means a tap does nothing until it becomes a charge.
@export var root_heavy: TaijutsuMove
## X pressed within dash_light_window after a dash.
@export var root_dash_light: TaijutsuMove
## Y held for charge_time, then released.
@export var root_charge: TaijutsuMove

@export_group("Inputs")
@export var charge_time: float = 0.5
@export var dash_light_window: float = 0.2
## How early an input may be pressed before its cancel window opens and still count.
@export var input_buffer: float = 0.15


## The move an input starts. `current` is the move whose cancel window is open, or null from
## neutral. Returns null if the input does nothing.
func move_for(input: ComboInput, current: TaijutsuMove = null) -> TaijutsuMove:
	if current != null and (input == ComboInput.LIGHT or input == ComboInput.HEAVY):
		return current.next_for(input)
	match input:
		ComboInput.LIGHT:
			return root_light
		ComboInput.HEAVY:
			return root_heavy
		ComboInput.DASH_LIGHT:
			return root_dash_light
		ComboInput.CHARGE:
			return root_charge
	return null
