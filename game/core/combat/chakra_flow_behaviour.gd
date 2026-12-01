class_name ChakraFlowBehaviour
extends EnhancementBehaviour
## Water enhancement: Chakra Flow (T-089, docs/tech/combat-model.md §4).
## - Hits apply Saturated (`saturation`).
## - Every enhancement hit (including jutsu hits) grants bonus chakra equal to
##   `bonus_per_enemy * tagged_enemies`, counted after this hit's gain.
## - Reaching 3 stacks deals light water damage (an AFTER_EFFECT) and grants a
##   large chakra burst, then resets.

var _vfx: ChakraFlowVfx

## Diagnostics for tests and tuning inspection.
var bonus_triggers: int = 0
var payoffs_triggered: int = 0
var total_bonus_chakra_granted: float = 0.0
var total_payoff_chakra_granted: float = 0.0


func _def() -> ChakraFlowEnhancementDef:
	if definition is ChakraFlowEnhancementDef:
		return definition as ChakraFlowEnhancementDef
	return null


func on_activated() -> void:
	_ensure_vfx()


func on_deactivated() -> void:
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.clear_all()


func on_gain(enemy: Node, count: int) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var max_stacks: int = _max_stacks_for(enemy)
	if count < max_stacks:
		var vfx: ChakraFlowVfx = _ensure_vfx()
		if vfx != null:
			vfx.update_saturated_pip(enemy, count, _pip_color())


func on_payoff(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var def: ChakraFlowEnhancementDef = _def()
	var dmg: float = def.payoff_damage if def != null else 10.0
	var burst: float = def.payoff_chakra_burst if def != null else 18.0
	var kb: float = def.payoff_knockback if def != null else 1.6
	var pos: Vector3 = (enemy as Node3D).global_position if enemy is Node3D else Vector3.ZERO

	payoffs_triggered += 1
	var dir: Vector3 = Vector3.ZERO
	if enemy is Node3D and rules.owner_actor is Node3D and is_instance_valid(rules.owner_actor):
		var away: Vector3 = pos - (rules.owner_actor as Node3D).global_position
		away.y = 0.0
		if not away.is_zero_approx():
			dir = away.normalized()

	# Light single-target water damage as an after-effect (never re-triggers enhancements).
	rules.deal_after_effect(enemy, dmg, dir * kb, [], pos + Vector3.UP * 0.9, Element.Kind.WATER)
	if rules.owner_actor != null and is_instance_valid(rules.owner_actor) and rules.owner_actor.has_method(&"deliver_jutsu_feedback") and enemy is Node3D:
		rules.owner_actor.call(&"deliver_jutsu_feedback", enemy as Node3D, pos + Vector3.UP * 0.9, dir, dmg, Hit.Reaction.STAGGER, true)

	# Large chakra burst (always full, never diminished).
	var granted: float = rules.grant_bonus_chakra(burst, enemy.get_instance_id(), false)
	total_payoff_chakra_granted += granted

	var vfx: ChakraFlowVfx = _ensure_vfx()
	if vfx != null:
		vfx.update_saturated_pip(enemy, 0, _pip_color())
		vfx.spawn_payoff_splash(pos, _pip_color())
		if rules.owner_actor is Node3D and is_instance_valid(rules.owner_actor):
			vfx.spawn_chakra_stream(pos, rules.owner_actor as Node3D, true, _pip_color())
		vfx.play_sound(pos, true, def)


func on_enhancement_hit(enemy: Node, _hit: Dictionary) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var def: ChakraFlowEnhancementDef = _def()
	var per_enemy: float = def.bonus_per_enemy if def != null else 2.5
	var diminish: bool = def.apply_diminishing if def != null else false
	var tagged: int = rules.tagged_count()
	if tagged <= 0 or per_enemy <= 0.0:
		return

	var amount: float = per_enemy * float(tagged)
	var granted: float = rules.grant_bonus_chakra(amount, enemy.get_instance_id(), diminish)
	bonus_triggers += 1
	total_bonus_chakra_granted += granted

	var vfx: ChakraFlowVfx = _ensure_vfx()
	if vfx != null and enemy is Node3D:
		var pos: Vector3 = (enemy as Node3D).global_position
		if rules.owner_actor is Node3D and is_instance_valid(rules.owner_actor):
			vfx.spawn_chakra_stream(pos, rules.owner_actor as Node3D, false, _pip_color())
		vfx.play_sound(pos, false, def)


func tick(_delta: float, _tagged_count: int) -> void:
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.sync_saturated_pips(rules.tagged_enemies(), _pip_color())


func _ensure_vfx() -> ChakraFlowVfx:
	if _vfx != null and is_instance_valid(_vfx):
		return _vfx
	if rules == null or not rules.is_inside_tree():
		return null
	var existing: Node = rules.get_node_or_null("ChakraFlowVfx")
	if existing is ChakraFlowVfx:
		_vfx = existing as ChakraFlowVfx
		return _vfx
	_vfx = ChakraFlowVfx.new()
	_vfx.name = "ChakraFlowVfx"
	rules.add_child(_vfx)
	return _vfx


func _pip_color() -> Color:
	return definition.pip_color if definition != null else Color(0.37254902, 0.72156863, 1.0, 1.0)


func _max_stacks_for(enemy: Node) -> int:
	var stacks_var: Variant = enemy.get(&"stacks")
	if stacks_var is EnhancementStacks and (stacks_var as EnhancementStacks).profile != null:
		return (stacks_var as EnhancementStacks).profile.max_stacks
	return 3
