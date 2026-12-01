class_name EnhancementBehaviour
extends RefCounted
## Hook interface implemented by each nature's enhancement (T-085):
## Combustion (Fire, T-088), Chakra Flow (Water, T-089), and Overcharge (Lightning, T-090).
##
## EnhancementRules owns the instance and calls these hooks in combat-model.md §2 & §4 order:
## - on_gain(enemy, count): after a stack is gained (including spread gains).
## - on_payoff(enemy): when a gain reaches max stacks and resets to 0.
## - on_enhancement_hit(enemy, hit): step 4 of hit resolution, after this hit's own gain/payoff.
## - end_of_frame(): once at the end of any physics frame with gains; read rules.gained_this_frame().
## - tick(delta, tagged_count): every physics step with the count of currently tagged enemies.

var rules: EnhancementRules
var definition: EnhancementDef


func setup(p_rules: EnhancementRules, p_definition: EnhancementDef) -> void:
	rules = p_rules
	definition = p_definition


func on_activated() -> void:
	pass


func on_deactivated() -> void:
	pass


func on_gain(_enemy: Node, _count: int) -> void:
	pass


func on_payoff(_enemy: Node) -> void:
	pass


func on_enhancement_hit(_enemy: Node, _hit: Dictionary) -> void:
	pass


func end_of_frame() -> void:
	pass


func tick(_delta: float, _tagged_count: int) -> void:
	pass
