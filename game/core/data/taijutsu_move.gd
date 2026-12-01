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

@export_group("Reach and air force (T-110)")
## R: the farthest enemy center (meters, horizontal, from where the strike starts) this move
## hits. The strike's air pressure carries past the limb to here. This one number drives target
## selection, the damage volume and the air-force effect. 0 keeps a limb-only strike.
@export var pressure_reach: float = 0.0
## Full width (meters) of the air-pressure lane, centered on the committed strike direction.
@export var pressure_width: float = 1.2
## Height band (meters above the feet) of the air-pressure lane: x = bottom, y = top.
@export var pressure_height: Vector2 = Vector2(0.15, 1.65)
## Near edge (meters ahead of the strike origin) where the pressure lane begins.
@export var pressure_start: float = 0.25
## Air-force look: a kick sweep (an arc crossing the lane) or a palm burst (a straight push).
@export_enum("Kick sweep:0", "Palm burst:1") var air_force_shape: int = 0
## Kick sweep only: +1 crosses the lane from the strike's right to its left (a right-leg
## roundhouse), -1 the other way.
@export_range(-1.0, 1.0, 2.0) var air_force_sweep: float = 1.0
## Seconds, in move time from contact, for the air front to travel out to the reach. Gameplay
## owns this: the pressure lane grows with the front (see pressure_extent), so a far enemy is hit
## when the air arrives, and the effect only follows it.
@export var air_force_travel: float = 0.07
## Seconds the spent air lingers once the front lands (restrained persistence).
@export var air_force_linger: float = 0.14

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

## T-110: true when the strike carries air pressure past the limb.
func has_pressure() -> bool:
	return pressure_reach > 0.0

## T-110: the authored maximum attack range R (meters, horizontal, from the strike origin).
## Limb-only moves fall back to their limb reach.
func max_reach() -> float:
	return pressure_reach if has_pressure() else strike_reach()

## T-110: 0..1, the eased share of the lane the air front has covered `t` move seconds after
## contact (fast out of the limb, settling onto the reach).
func pressure_front(t: float) -> float:
	if t < 0.0:
		return 0.0
	if air_force_travel <= 0.0:
		return 1.0
	var f: float = clampf(t / air_force_travel, 0.0, 1.0)
	return 1.0 - (1.0 - f) * (1.0 - f)

## T-110: how far (meters from the strike origin) the pressure lane reaches `t` seconds after contact.
func pressure_extent(t: float) -> float:
	return lerpf(pressure_start, pressure_reach, pressure_front(t))
