class_name OverchargeBehaviour
extends EnhancementBehaviour
## Lightning enhancement: Overcharge (T-090, docs/tech/combat-model.md §4).
## - Hits apply Charged (`charge`).
## - Each Charged enemy grants capped movement speed and uncapped attack speed.
## - At 3 stacks: lightning damage (after-effect) and a stun routed through EnemyControl,
##   then resets stacks to 0.

var _vfx: OverchargeVfx

## Diagnostics for tests and tuning inspection.
var payoffs_triggered: int = 0
var last_tagged_count: int = 0


func _def() -> OverchargeEnhancementDef:
	if definition is OverchargeEnhancementDef:
		return definition as OverchargeEnhancementDef
	return null


func on_activated() -> void:
	_ensure_vfx()
	_apply_speed_from_count(rules.tagged_count())


func on_deactivated() -> void:
	rules.reset_speed_multipliers()
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.clear_all()


func on_gain(enemy: Node, count: int) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var max_stacks: int = _max_stacks_for(enemy)
	if count < max_stacks:
		var vfx: OverchargeVfx = _ensure_vfx()
		if vfx != null:
			vfx.update_charged_pip(enemy, count, _pip_color())
			if enemy is Node3D:
				vfx.play_sound((enemy as Node3D).global_position, false, _def())
	_apply_speed_from_count(rules.tagged_count())


func on_payoff(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var def: OverchargeEnhancementDef = _def()
	var dmg: float = def.payoff_damage if def != null else 16.0
	var stun_dur: float = def.payoff_stun_duration if def != null else 1.6
	var pos: Vector3 = (enemy as Node3D).global_position if enemy is Node3D else Vector3.ZERO

	payoffs_triggered += 1
	var statuses: Array[Dictionary] = [{
		StatusSet.ID: StatusSet.STUNNED,
		StatusSet.DURATION: stun_dur,
	}]
	rules.deal_after_effect(enemy, dmg, Vector3.ZERO, statuses, pos + Vector3.UP * 0.9, Element.Kind.LIGHTNING)
	if rules.owner_actor != null and is_instance_valid(rules.owner_actor) and rules.owner_actor.has_method(&"deliver_jutsu_feedback") and enemy is Node3D:
		rules.owner_actor.call(&"deliver_jutsu_feedback", enemy as Node3D, pos + Vector3.UP * 0.9, Vector3.DOWN, dmg, Hit.Reaction.STAGGER, true)

	var vfx: OverchargeVfx = _ensure_vfx()
	if vfx != null:
		vfx.update_charged_pip(enemy, 0, _pip_color())
		vfx.spawn_lightning_strike(pos, _pip_color())
		var actual_stun: float = stun_dur
		var control_var: Variant = enemy.get(&"control")
		if control_var is EnemyControl:
			actual_stun = (control_var as EnemyControl).stun_remaining
		if actual_stun > 0.0:
			vfx.spawn_stun_tell(enemy, actual_stun, _pip_color())
		vfx.play_sound(pos, true, def)

	# Recount immediately since cashing out this target removes 1 Charged enemy.
	_apply_speed_from_count(rules.tagged_count())


func tick(_delta: float, tagged_count: int) -> void:
	_apply_speed_from_count(tagged_count)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.sync_charged_pips(rules.tagged_enemies(), _pip_color())


func _apply_speed_from_count(tagged_count: int) -> void:
	last_tagged_count = maxi(0, tagged_count)
	var def: OverchargeEnhancementDef = _def()
	var move_per: float = def.move_speed_per_enemy if def != null else 0.08
	var move_cap: float = def.move_speed_cap if def != null else 1.40
	var atk_per: float = def.attack_speed_per_enemy if def != null else 0.12

	rules.set_move_speed_multiplier(1.0 + move_per * float(last_tagged_count), move_cap)
	rules.set_attack_speed_multiplier(1.0 + atk_per * float(last_tagged_count))

	var vfx: OverchargeVfx = _ensure_vfx()
	if vfx != null and rules.owner_actor is Node3D and is_instance_valid(rules.owner_actor):
		vfx.set_player_speed_tell(rules.owner_actor as Node3D, last_tagged_count, _pip_color())


func _ensure_vfx() -> OverchargeVfx:
	if _vfx != null and is_instance_valid(_vfx):
		return _vfx
	if rules == null or not rules.is_inside_tree():
		return null
	var existing: Node = rules.get_node_or_null("OverchargeVfx")
	if existing is OverchargeVfx:
		_vfx = existing as OverchargeVfx
		return _vfx
	_vfx = OverchargeVfx.new()
	_vfx.name = "OverchargeVfx"
	rules.add_child(_vfx)
	return _vfx


func _pip_color() -> Color:
	return definition.pip_color if definition != null else Color(0.70980392, 0.54901961, 1.0, 1.0)


func _max_stacks_for(enemy: Node) -> int:
	var stacks_var: Variant = enemy.get(&"stacks")
	if stacks_var is EnhancementStacks and (stacks_var as EnhancementStacks).profile != null:
		return (stacks_var as EnhancementStacks).profile.max_stacks
	return 3
