class_name CombustionBehaviour
extends EnhancementBehaviour
## Fire enhancement: Combustion (T-088, docs/tech/combat-model.md §4).
## - Hits apply Burning (`combustion`).
## - Every stack gain triggers an explosion centred on that enemy: small at 1 and 2,
##   large and higher-damage at 3, then reset.
## - Enhancement hits open an end-of-frame spread to every OTHER Burning enemy, gated to
##   once per `spread_gate` (0.5 s), skipping enemies that already gained this frame.
## - All explosions are AFTER_EFFECT hits so they never add stacks or trigger spreads.

var _spread_cooldown: float = 0.0
var _spread_requested: bool = false
var _spread_origin: Vector3 = Vector3.ZERO
var _vfx: CombustionVfx

## Diagnostics for tests and tuning inspection.
var small_explosions_triggered: int = 0
var large_explosions_triggered: int = 0
var spreads_triggered: int = 0
var spread_targets_hit: int = 0


func _def() -> CombustionEnhancementDef:
	if definition is CombustionEnhancementDef:
		return definition as CombustionEnhancementDef
	return null


func on_activated() -> void:
	_spread_cooldown = 0.0
	_spread_requested = false
	_ensure_vfx()


func on_deactivated() -> void:
	_spread_requested = false
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.clear_all()


func on_gain(enemy: Node, count: int) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var max_stacks: int = _max_stacks_for(enemy)
	if count < max_stacks:
		_trigger_explosion(enemy, false)
		var vfx: CombustionVfx = _ensure_vfx()
		if vfx != null:
			vfx.update_burning_pip(enemy, count, _pip_color())


func on_payoff(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var vfx: CombustionVfx = _ensure_vfx()
	if vfx != null:
		vfx.update_burning_pip(enemy, 0, _pip_color())
	_trigger_explosion(enemy, true)


func on_enhancement_hit(enemy: Node, _hit: Dictionary) -> void:
	_spread_requested = true
	if enemy is Node3D and is_instance_valid(enemy):
		_spread_origin = (enemy as Node3D).global_position


func end_of_frame() -> void:
	if not _spread_requested:
		return
	_spread_requested = false
	if _spread_cooldown > 0.0:
		return

	var targets: Array[Node] = []
	for candidate: Node in rules.tagged_enemies():
		if rules.gained_this_frame_has(candidate):
			continue
		targets.append(candidate)

	if targets.is_empty():
		return

	var gate: float = _def().spread_gate if _def() != null else 0.5
	_spread_cooldown = maxf(0.0, gate)
	spreads_triggered += 1
	var vfx: CombustionVfx = _ensure_vfx()
	var color: Color = _pip_color()
	for target: Node in targets:
		if not is_instance_valid(target):
			continue
		spread_targets_hit += 1
		if vfx != null and target is Node3D:
			vfx.spawn_spread_tell(_spread_origin, (target as Node3D).global_position, color)
		rules.apply_stack(target, false)


func tick(delta: float, _tagged_count: int) -> void:
	if _spread_cooldown > 0.0:
		_spread_cooldown = maxf(0.0, _spread_cooldown - delta)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.sync_burning_pips(rules.tagged_enemies(), _pip_color())


func spread_cooldown_remaining() -> float:
	return _spread_cooldown


func _trigger_explosion(epicenter: Node, is_large: bool) -> void:
	var def: CombustionEnhancementDef = _def()
	var damage: float = (def.large_damage if is_large else def.small_damage) if def != null else (24.0 if is_large else 7.0)
	var radius: float = (def.large_radius if is_large else def.small_radius) if def != null else (3.4 if is_large else 1.9)
	var knockback_strength: float = (def.large_knockback if is_large else def.small_knockback) if def != null else (4.2 if is_large else 1.2)
	var center: Vector3 = (epicenter as Node3D).global_position if epicenter is Node3D else Vector3.ZERO

	if is_large:
		large_explosions_triggered += 1
	else:
		small_explosions_triggered += 1

	var targets: Array[Node] = _enemies_in_radius(epicenter, center, radius)
	for target: Node in targets:
		var dir: Vector3 = Vector3.ZERO
		if target is Node3D and target != epicenter:
			var delta_xz: Vector3 = (target as Node3D).global_position - center
			delta_xz.y = 0.0
			if not delta_xz.is_zero_approx():
				dir = delta_xz.normalized()
		elif rules.owner_actor is Node3D and is_instance_valid(rules.owner_actor):
			var away: Vector3 = center - (rules.owner_actor as Node3D).global_position
			away.y = 0.0
			if not away.is_zero_approx():
				dir = away.normalized()
		var hit_pos: Vector3 = ((target as Node3D).global_position + Vector3.UP * 0.9) if target is Node3D else center
		var hit: Dictionary = rules.build_after_effect_hit(
			damage,
			dir * knockback_strength,
			[],
			hit_pos,
			Element.Kind.EMBER
		)
		if is_large and def != null:
			hit[Hit.REACTION] = def.large_reaction
		if target.has_method(&"take_hit"):
			target.call(&"take_hit", hit)

	var vfx: CombustionVfx = _ensure_vfx()
	if vfx != null:
		vfx.spawn_explosion(center, radius, is_large, _pip_color())
		vfx.play_explosion_sound(center, is_large, def)

	if is_large:
		_apply_large_feedback(center, epicenter, targets, def)


func _apply_large_feedback(center: Vector3, epicenter: Node, targets: Array[Node], def: CombustionEnhancementDef) -> void:
	var owner: Node = rules.owner_actor
	if owner == null or not is_instance_valid(owner):
		return
	var profile_var: Variant = owner.get(&"feedback_profile")
	if not (profile_var is CombatFeedbackProfile):
		return
	var profile: CombatFeedbackProfile = profile_var as CombatFeedbackProfile
	if not profile.enabled:
		return

	var impact_class: CombatFeedbackProfile.Impact = def.large_hit_stop if def != null else CombatFeedbackProfile.Impact.HEAVY
	var owner_channel: Variant = owner.get(&"time_scale_channel")
	if owner_channel is TimeScaleChannel:
		profile.request_impact(owner_channel as TimeScaleChannel, impact_class)
	for target: Node in targets:
		if not is_instance_valid(target):
			continue
		var target_channel: Variant = target.get(&"time_scale_channel")
		if target_channel is TimeScaleChannel:
			profile.request_impact(target_channel as TimeScaleChannel, impact_class)

	var feedback_var: Variant = owner.get(&"_feedback")
	if feedback_var is ImpactFeedback:
		var feedback: ImpactFeedback = feedback_var as ImpactFeedback
		var shake_dir: Vector3 = Vector3.FORWARD
		if owner is Node3D:
			var d: Vector3 = center - (owner as Node3D).global_position
			d.y = 0.0
			if not d.is_zero_approx():
				shake_dir = d.normalized()
		var reaction_class: int = int(def.large_shake_reaction) if def != null else int(Hit.Reaction.KNOCKDOWN)
		var detail: Dictionary = {
			ImpactFeedback.REACTION: reaction_class,
			ImpactFeedback.TARGET: epicenter,
			ImpactFeedback.DAMAGE: def.large_damage if def != null else 24.0,
		}
		# Pass null sound so CombustionVfx's voice-limited audio owns the explosion SFX.
		feedback.contact(center + Vector3.UP * 0.8, shake_dir, true, _pip_color(), null, detail)


func _enemies_in_radius(epicenter: Node, center: Vector3, radius: float) -> Array[Node]:
	var candidates: Array[Node] = []
	if epicenter != null and is_instance_valid(epicenter) and not epicenter.is_queued_for_deletion():
		candidates.append(epicenter)
	if rules != null and rules.is_inside_tree():
		for node: Node in rules.get_tree().get_nodes_in_group(&"enemies"):
			if is_instance_valid(node) and not node.is_queued_for_deletion() and not candidates.has(node):
				candidates.append(node)
	if rules != null:
		for node: Node in rules.tagged_enemies():
			if is_instance_valid(node) and not node.is_queued_for_deletion() and not candidates.has(node):
				candidates.append(node)

	var in_radius: Array[Node] = []
	var radius_sq: float = radius * radius
	for candidate: Node in candidates:
		if candidate == epicenter:
			in_radius.append(candidate)
			continue
		if candidate is Node3D:
			var p: Vector3 = (candidate as Node3D).global_position
			var dx: float = p.x - center.x
			var dz: float = p.z - center.z
			if dx * dx + dz * dz <= radius_sq:
				in_radius.append(candidate)
	return in_radius


func _ensure_vfx() -> CombustionVfx:
	if _vfx != null and is_instance_valid(_vfx):
		return _vfx
	if rules == null or not rules.is_inside_tree():
		return null
	var existing: Node = rules.get_node_or_null("CombustionVfx")
	if existing is CombustionVfx:
		_vfx = existing as CombustionVfx
		return _vfx
	_vfx = CombustionVfx.new()
	_vfx.name = "CombustionVfx"
	rules.add_child(_vfx)
	return _vfx


func _pip_color() -> Color:
	return definition.pip_color if definition != null else Color(1.0, 0.48, 0.24, 1.0)


func _max_stacks_for(enemy: Node) -> int:
	var stacks_var: Variant = enemy.get(&"stacks")
	if stacks_var is EnhancementStacks and (stacks_var as EnhancementStacks).profile != null:
		return (stacks_var as EnhancementStacks).profile.max_stacks
	return 3
