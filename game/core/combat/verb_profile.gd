class_name VerbProfile
extends RefCounted
## A nature's verbs, resolved for one use: jutsu overrides applied and scaled (taijutsu
## finishers use Nature.finisher_scale). Built by NatureVerbs.resolve(); shapes read this, never
## the Nature directly. Field names match Nature's, so JutsuDef.nature_overrides can name them.

var nature_id: StringName
var element: Element.Kind = Element.Kind.NONE
var effect_color: Color = Color.WHITE

# Damage
var is_jutsu: bool = false
var damage_multiplier: float = 1.0
var burn_dps: float = 0.0
var burn_duration: float = 0.0

# Control
var knockback: float = 0.0
var slow_amount: float = 0.0
var slow_duration: float = 0.0
var stun_duration: float = 0.0

# Ground effect
var ground_effect: Nature.GroundEffect = Nature.GroundEffect.NONE
var ground_effect_radius: float = 0.0
var ground_effect_duration: float = 0.0
var ground_effect_dps: float = 0.0

# On hit
var on_hit: Nature.OnHit = Nature.OnHit.NONE
var on_hit_radius: float = 0.0
var on_hit_max_targets: int = 0
var soak_duration: float = 0.0

## The fields copied from a Nature and open to overrides.
const FIELDS: PackedStringArray = [
	"damage_multiplier", "burn_dps", "burn_duration",
	"knockback", "slow_amount", "slow_duration", "stun_duration",
	"ground_effect", "ground_effect_radius", "ground_effect_duration", "ground_effect_dps",
	"on_hit", "on_hit_radius", "on_hit_max_targets", "soak_duration",
]


func has_ground_effect() -> bool:
	return ground_effect != Nature.GroundEffect.NONE


## The statuses one direct hit applies to its target (see StatusSet for the fields).
func statuses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if burn_dps > 0.0 and burn_duration > 0.0:
		out.append(StatusSet.burning(burn_duration, burn_dps))
	if slow_amount > 0.0 and slow_duration > 0.0:
		out.append(StatusSet.slowed(slow_duration, slow_amount))
	if stun_duration > 0.0:
		out.append(StatusSet.stunned(stun_duration))
	if on_hit == Nature.OnHit.SOAK and soak_duration > 0.0:
		out.append(StatusSet.soaked(soak_duration))
	return out
