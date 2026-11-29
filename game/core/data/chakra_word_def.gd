class_name ChakraWordDef
extends Resource
## A nature-bound chakra word woven from combinations of the 4 directional hand signs
## (Sign.UP / RIGHT / DOWN / LEFT). Single weave (RT) activates the standard buff;
## Twin weave (LT + RT) with both recipe and twin_recipe activates an Empowered tier.

enum BuffKind {
	FIRE_AOE_IMPACT,
	WATER_CLEAVE_HEAL,
	LIGHTNING_SPEED_ARC,
	EARTH_DURABILITY_KNOCKBACK,
	WIND_GUST_BLEED,
}

@export var id: StringName
@export var display_name: String
## Japanese calligraphy / kanji title adorning the edge of the sage scroll.
@export var ink_title: String
@export_multiline var description: String
@export var nature_element: Element.Kind = Element.Kind.NONE
@export var buff_kind: BuffKind = BuffKind.FIRE_AOE_IMPACT

@export_group("Recipe")
## Right-hand signs (Sign.UP / RIGHT / DOWN / LEFT). Used for both standard and empowered twin weave.
@export var recipe: Array[int] = []
## Left-hand signs for Empowered Twin Weave (LT + RT).
@export var twin_recipe: Array[int] = []

@export_group("Duration & Scaling")
@export var duration: float = 8.0
@export var empowered_duration: float = 12.0
@export var empowered_multiplier: float = 1.6

@export_group("Fire — AoE Impact")
@export var aoe_radius: float = 2.8
@export var aoe_damage: float = 14.0
@export var aoe_burn_dps: float = 5.0
@export var aoe_burn_duration: float = 3.0

@export_group("Water — Morphing Cleave & Heal")
@export var cleave_length: float = 3.6
@export var cleave_radius: float = 1.25
@export var cleave_damage_ratio: float = 0.75
@export var heal_per_damage: float = 0.35

@export_group("Lightning — Speed & Arc")
@export var move_speed_multiplier: float = 1.28
@export var attack_speed_multiplier: float = 1.25
@export var arc_radius: float = 4.2
@export var arc_max_targets: int = 2
@export var arc_damage_ratio: float = 0.65

@export_group("Earth — Durability & Knockback")
@export_range(0.0, 0.75) var damage_reduction: float = 0.35
@export var poise_armor: bool = true
@export var knockback_bonus: float = 6.5

@export_group("Wind — Rapid Gust & Stacking Bleed")
@export var gust_hits: int = 4
@export var gust_tick_interval: float = 0.14
@export var gust_radius: float = 2.2
@export var gust_damage: float = 3.5
@export var bleed_dps_per_stack: float = 2.5
@export var bleed_duration: float = 4.5
@export var bleed_max_stacks: int = 6


func is_valid() -> bool:
	return id != &"" and not recipe.is_empty() and duration > 0.0 and nature_element != Element.Kind.NONE


func has_twin_recipe() -> bool:
	return not twin_recipe.is_empty()


func duration_for(empowered: bool) -> float:
	return empowered_duration if empowered else duration


func scale_for(empowered: bool) -> float:
	return empowered_multiplier if empowered else 1.0


func matches_nature(nature: Nature) -> bool:
	return nature != null and nature.element == nature_element
