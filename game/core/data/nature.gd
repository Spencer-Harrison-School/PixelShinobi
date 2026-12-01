class_name Nature
extends Resource
## A chakra nature: the verbs it applies to every jutsu shape and taijutsu finisher, and the
## colors it gives the mage and its effects. Shapes never branch on a specific nature; they read
## these fields through NatureVerbs.

enum GroundEffect { NONE, FIRE_PATCH, PUDDLE, ELECTRIFY }
enum OnHit { NONE, SPREAD, SOAK, CHAIN }

## The material slots on shinobi_mage.glb. ScarfShadeA/B/C derive from Scarf unless set.
const SLOTS: PackedStringArray = [
	"Cloak", "Trim", "Scarf", "ScarfShadeA", "ScarfShadeB", "ScarfShadeC",
	"Trousers", "Hood", "Wraps", "Leather", "Ink", "Eyes",
]
## Brightness of ScarfShadeA/B/C relative to Scarf (see art/characters/shinobi/palettes.json).
const SCARF_SHADES: Dictionary[String, float] = {
	"ScarfShadeA": 0.92, "ScarfShadeB": 1.09, "ScarfShadeC": 0.84,
}

@export var id: StringName
@export var display_name: String
@export var element: Element.Kind = Element.Kind.NONE

@export_group("Jutsu")
## This nature's signature jutsu (v0.5 slot 1, T-086). Null for stub natures (Stone, Gale).
@export var jutsu: JutsuDef

@export_group("Damage")
## Multiplies a shape's (or move's) base damage.
@export var damage_multiplier: float = 1.0
## Burning: damage per second, applied for burn_duration seconds. 0 = no burn.
@export var burn_dps: float = 0.0
@export var burn_duration: float = 0.0

@export_group("Control")
## Impulse away from the hit, in m/s.
@export var knockback: float = 0.0
## Fraction of move speed removed (0..1), for slow_duration seconds.
@export_range(0.0, 1.0) var slow_amount: float = 0.0
@export var slow_duration: float = 0.0
@export var stun_duration: float = 0.0

@export_group("Ground effect")
@export var ground_effect: GroundEffect = GroundEffect.NONE
@export var ground_effect_radius: float = 0.0
@export var ground_effect_duration: float = 0.0
## Damage per second to enemies standing in the effect.
@export var ground_effect_dps: float = 0.0

@export_group("On hit")
@export var on_hit: OnHit = OnHit.NONE
## SPREAD / CHAIN: how far it reaches, and how many extra targets it affects.
@export var on_hit_radius: float = 0.0
@export var on_hit_max_targets: int = 0
## SOAK: how long the target stays Soaked.
@export var soak_duration: float = 0.0

@export_group("Taijutsu")
## Finishers apply the same verbs scaled by this (durations, damage, radii, knockback).
@export var finisher_scale: float = 0.5

@export_group("Colors")
## Material-slot colors for the mage, by slot name (see SLOTS). Missing slots keep the model's
## own material.
@export var slot_colors: Dictionary[String, Color] = {}
## Jutsu and VFX color.
@export var effect_color: Color = Color.WHITE


## The color for a material slot, or null if the nature leaves it alone.
## ScarfShadeA/B/C fall back to Scarf scaled by SCARF_SHADES.
func slot_color(slot: String) -> Variant:
	if slot_colors.has(slot):
		return slot_colors[slot]
	if SCARF_SHADES.has(slot) and slot_colors.has("Scarf"):
		var base: Color = slot_colors["Scarf"]
		var k: float = SCARF_SHADES[slot]
		return Color(clampf(base.r * k, 0.0, 1.0), clampf(base.g * k, 0.0, 1.0),
				clampf(base.b * k, 0.0, 1.0), base.a)
	return null
