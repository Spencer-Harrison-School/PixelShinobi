class_name ChakraWordDef
extends Resource
## A woven word in v0.5 (T-084):
## - ENHANCEMENT: one per nature, turns on the nature's enhancement for 30 s.
## - POWER: generic (nature_element == NONE) or nature-specific modifier stored
##   until the next jutsu cast uses up both power-word slots.

enum WordKind {
	ENHANCEMENT,
	POWER,
}

@export var id: StringName
@export var display_name: String
## Japanese calligraphy / kanji title adorning the edge of the sage scroll.
@export var ink_title: String
@export_multiline var description: String
@export var word_kind: WordKind = WordKind.ENHANCEMENT
## Element.Kind.NONE for generic power words available to every nature.
@export var nature_element: Element.Kind = Element.Kind.NONE

@export_group("Recipe")
## Right-hand directional signs (Sign.UP / RIGHT / DOWN / LEFT).
@export var recipe: Array[int] = []
## Legacy field kept empty for compatibility with v0.4 callers (twin weave is retired).
var twin_recipe: Array[int] = []

@export_group("Enhancement")
@export var duration: float = 30.0
## The enhancement rules/stack definition activated while this word is running (T-085).
@export var enhancement: EnhancementDef

@export_group("Power Word")
## Multiplier applied to the next jutsu's damage (1.0 = no change, 1.25 = +25%).
@export var damage_multiplier: float = 1.0
## Multiplier applied to the next jutsu's range / radius / width / length (1.0 = no change).
@export var range_multiplier: float = 1.0
## Upper cap when this power word is doubled (same word in both slots).
@export var max_damage_multiplier: float = 1.5
@export var max_range_multiplier: float = 1.5


func is_enhancement() -> bool:
	return word_kind == WordKind.ENHANCEMENT


func is_power_word() -> bool:
	return word_kind == WordKind.POWER


func is_valid() -> bool:
	if id == &"" or recipe.is_empty():
		return false
	if is_enhancement():
		return duration > 0.0 and nature_element != Element.Kind.NONE
	return damage_multiplier > 1.0 or range_multiplier > 1.0


func has_twin_recipe() -> bool:
	return false


func matches_nature(nature: Nature) -> bool:
	if is_power_word():
		if nature_element == Element.Kind.NONE:
			return true
		return nature != null and nature.element == nature_element
	return nature != null and nature.element == nature_element
