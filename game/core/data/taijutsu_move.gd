class_name TaijutsuMove
extends Resource
## One taijutsu move and the moves it links into. Timings are in seconds; distances in meters.

@export var id: StringName
@export var display_name: String

@export_group("Hit")
@export var damage: float = 5.0
@export var knockback: float = 0.0
## Upward impulse (launchers).
@export var launch: float = 0.0
## How long a hit enemy is staggered.
@export var stagger_time: float = 0.0
## Breaks an enemy's guard.
@export var breaks_guard: bool = false
## Hitbox box size and its offset from the player (local space, -Z forward).
@export var hitbox_size: Vector3 = Vector3(1.2, 1.0, 1.0)
@export var hitbox_offset: Vector3 = Vector3(0.0, 0.8, -0.9)

@export_group("Timing")
@export var startup: float = 0.08
@export var active: float = 0.08
@export var recovery: float = 0.2
## After the active frames end, the next input links within this many seconds.
@export var cancel_window: float = 0.25
## Forward travel over startup + active.
@export var lunge: float = 0.0
## Can't be interrupted while swinging (Stone Fist).
@export var armored: bool = false

@export_group("Chakra")
## Chakra added on hit (before diminishing returns on the same target).
@export var chakra_flow: float = 2.0
## Ends a string: applies the nature's verbs at Nature.finisher_scale.
@export var is_finisher: bool = false

@export_group("Rhythm")
## Flowing Palm: the next input must land within this window after the cancel window opens.
## 0 = no rhythm.
@export var rhythm_window: float = 0.0

@export_group("Links")
@export var next_light: TaijutsuMove
@export var next_heavy: TaijutsuMove


func total_time() -> float:
	return startup + active + recovery


func next_for(input: TaijutsuStyle.ComboInput) -> TaijutsuMove:
	match input:
		TaijutsuStyle.ComboInput.LIGHT:
			return next_light
		TaijutsuStyle.ComboInput.HEAVY:
			return next_heavy
	return null
