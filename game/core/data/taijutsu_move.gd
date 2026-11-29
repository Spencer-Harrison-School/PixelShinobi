class_name TaijutsuMove
extends Resource
## Authored strike. Gameplay seconds/meters are authoritative; animation uses matching phase markers.

@export var id: StringName
@export var display_name: String
@export var input: TaijutsuStyle.ComboInput = TaijutsuStyle.ComboInput.LIGHT
@export var animation: StringName
@export var entry_stances: Array[StringName] = [&"neutral", &"left", &"right"]
@export var exit_stance: StringName = &"neutral"
@export var preferred_distance: Vector2 = Vector2(0.0, 1.5)
@export var striking_bone: StringName = &"Foot_R"
@export var contact_family: StringName = &"kick"

@export_group("Hit")
## One recorded impact, played at original pitch on confirmed contact only.
@export var hit_sound: AudioStream
@export var damage: float = 5.0
## Legacy impulse and impact feedback for moves without an authored reaction.
@export var knockback: float = 0.0
## -1 preserves legacy hit behavior for existing move resources.
@export_enum("Legacy:-1", "Stun:0", "Stagger:1", "Flyback:2", "Pop-up:3", "Knockdown:4")
var reaction: int = -1
## Positive pushes away from the attacker; negative pulls toward them.
@export var hit_translation: float = 0.0
@export var hitbox_size: Vector3 = Vector3(0.45, 0.45, 0.45)
@export var hitbox_offset: Vector3 = Vector3(0.0, 0.8, -0.9)
## T-065: more boxes for wide or sweeping strikes, in the same local frame as hitbox_offset
## (-Z forward, from the character's feet). Each AABB is position (min corner) + size.
## The primary box follows the striking bone; these stay fixed to the strike direction.
@export var extra_hitboxes: Array[AABB] = []
@export var chakra_flow: float = 2.0

@export_group("Timing")
@export var startup: float = 0.08
@export var active: float = 0.08
@export var recovery: float = 0.2
## Earliest seconds into recovery that a follow-up can start.
@export var transition_time: float = 0.04
## Normalized source-clip phase boundaries, used for phase-aligned playback.
@export var animation_contact: float = 0.35
@export var animation_recovery: float = 0.50
## Crossfade into the move's anticipation pose (0.0 jumps straight in; positive values cap at 75% of startup).
@export var blend_time: float = 0.0
@export var lunge: float = 0.0
## Cumulative displacement over startup+active. Null means linear.
@export var travel_curve: Curve
@export var pivot_degrees: float = 35.0
## T-065: the most (meters) aim assist may stretch or shorten this move's startup step to land
## on its target. It rides the move's own travel_curve, so a move with no lunge never pulls.
@export var magnetism: float = 0.25

func total_time() -> float:
	return startup + active + recovery

func travel_at(t: float) -> float:
	var fraction: float = clampf(t / maxf(startup + active, 0.001), 0.0, 1.0)
	return lunge * (travel_curve.sample_baked(fraction) if travel_curve != null else fraction)

## Forward step (meters) covered during startup; the magnetism pull is spread over it.
func startup_travel() -> float:
	return travel_at(startup)

## Ground distance from the feet to the primary hitbox's center once startup's step is done.
func strike_reach() -> float:
	return maxf(0.0, -hitbox_offset.z) + startup_travel()
