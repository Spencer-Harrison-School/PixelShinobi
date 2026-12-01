class_name EnhancementRules
extends Node
## Player-side enhancement rules node (T-085, docs/tech/combat-model.md §2 & §4).
## Owned as a child of PlayerController (not an autoload). Receives hit results via
## on_hit_resolved(), manages the active EnhancementBehaviour, runs end-of-frame batching
## (for Fire's spread), and exposes shared after-effect, chakra, and speed-modifier plumbing.

var owner_actor: Node
var word_state: ChakraWordState
var chakra_bar: ChakraBar

var _active_def: EnhancementDef
var _behaviour: EnhancementBehaviour
var _gained_this_frame: Array[Node] = []
var _tracked_enemies: Array[Node] = []
var _end_of_frame_pending: bool = false


func setup(p_owner: Node, p_word_state: ChakraWordState, p_chakra_bar: ChakraBar) -> void:
	owner_actor = p_owner
	word_state = p_word_state
	chakra_bar = p_chakra_bar
	_sync_active()


## Returns the currently active EnhancementDef from T-084's ChakraWordState, or null.
func active_definition() -> EnhancementDef:
	if word_state == null or not word_state.is_active():
		return null
	var word: ChakraWordDef = word_state.enhancement_word()
	if word == null or word.enhancement == null or not word.enhancement.is_valid():
		return null
	return word.enhancement


func is_active() -> bool:
	return active_definition() != null


func active_behaviour() -> EnhancementBehaviour:
	_sync_active()
	return _behaviour


## Stamps active enhancement stack metadata onto a direct or jutsu hit before delivery.
## After-effect hits are never stamped.
func stamp_hit(hit: Dictionary) -> void:
	if not Hit.feeds_enhancements(hit):
		return
	var def: EnhancementDef = active_definition()
	if def == null:
		return
	hit[Hit.STACK] = def.stack_id
	hit[Hit.STACK_DECAY] = def.decay_time
	hit[Hit.STACK_COLOR] = def.pip_color


## Receives hit results from PlayerController.on_hit_resolved() (combat-model.md §2).
func on_hit_resolved(enemy: Node, hit: Dictionary, result: Dictionary) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	_sync_active()
	if _active_def == null or _behaviour == null:
		return
	if not bool(result.get(HitResolution.ENHANCEMENT_HIT, false)):
		return
	if bool(result.get(HitResolution.GAINED, false)):
		var paid_off: bool = bool(result.get(HitResolution.PAID_OFF, false))
		var count: int = _max_stacks_for(enemy) if paid_off else int(result.get(HitResolution.STACKS, 0))
		_record_gain(enemy, true)
		_behaviour.on_gain(enemy, count)
		if paid_off:
			_behaviour.on_payoff(enemy)
	else:
		apply_stack(enemy, true, bool(result.get(HitResolution.KILLED, false)))
	_behaviour.on_enhancement_hit(enemy, hit)


## Adds +1 of the active enhancement's stack directly to `enemy` (used for unstamped hits
## and for spread gains such as Fire's end-of-frame spread). Returns true if it paid off.
func apply_stack(enemy: Node, record_in_frame: bool = false, clear_if_killed: bool = false) -> bool:
	if enemy == null or not is_instance_valid(enemy):
		return false
	_sync_active()
	if _active_def == null or _behaviour == null:
		return false
	var stacks: EnhancementStacks = _stacks_of(enemy)
	if stacks == null:
		return false
	var paid_off: bool = stacks.gain(_active_def.stack_id, _active_def.decay_time, _active_def.pip_color)
	var count: int = stacks.profile.max_stacks if paid_off else stacks.count
	if enemy.has_method(&"_update_pips"):
		enemy.call(&"_update_pips")
	_record_gain(enemy, record_in_frame)
	_behaviour.on_gain(enemy, count)
	if paid_off:
		_behaviour.on_payoff(enemy)
	if clear_if_killed:
		stacks.clear()
		if enemy.has_method(&"_update_pips"):
			enemy.call(&"_update_pips")
	return paid_off


## Advances the active behaviour's per-frame tick and detects enhancement expiration.
func step(delta: float) -> void:
	_sync_active()
	if _active_def == null or _behaviour == null:
		return
	if not is_finite(delta) or delta <= 0.0:
		return
	_behaviour.tick(delta, tagged_count(_active_def.stack_id))


## Runs the end-of-frame hook once for all enemies that gained a stack this frame, then clears
## the frame list. Scheduled via call_deferred when in the scene tree and callable directly in tests.
func flush_end_of_frame() -> void:
	if not _end_of_frame_pending:
		return
	_end_of_frame_pending = false
	_sync_active()
	if _active_def != null and _behaviour != null:
		_behaviour.end_of_frame()
	_gained_this_frame.clear()


## Enemies that gained a stack from an enhancement hit during the current physics frame.
func gained_this_frame() -> Array[Node]:
	var out: Array[Node] = []
	for enemy: Node in _gained_this_frame:
		if is_instance_valid(enemy):
			out.append(enemy)
	return out


func gained_this_frame_has(enemy: Node) -> bool:
	return enemy != null and _gained_this_frame.has(enemy)


## Living enemies currently holding at least 1 stack of `stack_id` (defaults to active stack_id).
func tagged_enemies(stack_id: StringName = &"") -> Array[Node]:
	var target_id: StringName = stack_id
	if target_id == &"" and _active_def != null:
		target_id = _active_def.stack_id
	var candidates: Array[Node] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			if is_instance_valid(node) and not candidates.has(node):
				candidates.append(node)
	var alive_tracked: Array[Node] = []
	for node: Node in _tracked_enemies:
		if not is_instance_valid(node):
			continue
		var stacks: EnhancementStacks = _stacks_of(node)
		if stacks != null and stacks.count > 0:
			alive_tracked.append(node)
			if not candidates.has(node):
				candidates.append(node)
	_tracked_enemies = alive_tracked

	var tagged: Array[Node] = []
	for enemy: Node in candidates:
		if enemy.is_queued_for_deletion():
			continue
		var stacks: EnhancementStacks = _stacks_of(enemy)
		if stacks == null or stacks.count <= 0:
			continue
		if target_id != &"" and stacks.stack_id != target_id:
			continue
		tagged.append(enemy)
	return tagged


func tagged_count(stack_id: StringName = &"") -> int:
	return tagged_enemies(stack_id).size()


## Shared builder for payoff and explosion damage: always Hit.HitClass.AFTER_EFFECT.
func build_after_effect_hit(damage: float, knockback: Vector3 = Vector3.ZERO,
		statuses: Array[Dictionary] = [], position: Vector3 = Vector3.ZERO,
		element: Element.Kind = Element.Kind.NONE) -> Dictionary:
	return Hit.make(damage, knockback, statuses, owner_actor, element, position,
		Hit.HitClass.AFTER_EFFECT, 0)


## Sends a payoff or explosion hit as an after-effect so it can never re-trigger enhancements.
func deal_after_effect(target: Node, damage: float, knockback: Vector3 = Vector3.ZERO,
		statuses: Array[Dictionary] = [], position: Vector3 = Vector3.ZERO,
		element: Element.Kind = Element.Kind.NONE) -> Dictionary:
	var pos: Vector3 = position
	if pos == Vector3.ZERO and target is Node3D and is_instance_valid(target):
		pos = (target as Node3D).global_position + Vector3.UP * 0.9
	var hit: Dictionary = build_after_effect_hit(damage, knockback, statuses, pos, element)
	if target != null and is_instance_valid(target) and target.has_method(&"take_hit"):
		target.call(&"take_hit", hit)
	return hit


func grant_bonus_chakra(amount: float, target_id: int = 0, apply_diminishing: bool = false) -> float:
	if chakra_bar == null:
		return 0.0
	return chakra_bar.grant_bonus(amount, target_id, apply_diminishing)


func set_move_speed_multiplier(multiplier: float, max_cap: float = INF) -> void:
	if owner_actor != null and is_instance_valid(owner_actor) and owner_actor.has_method(&"set_move_speed_multiplier"):
		owner_actor.call(&"set_move_speed_multiplier", multiplier, max_cap)


func set_attack_speed_multiplier(multiplier: float, max_cap: float = INF) -> void:
	if owner_actor != null and is_instance_valid(owner_actor) and owner_actor.has_method(&"set_attack_speed_multiplier"):
		owner_actor.call(&"set_attack_speed_multiplier", multiplier, max_cap)


func reset_speed_multipliers() -> void:
	if owner_actor != null and is_instance_valid(owner_actor) and owner_actor.has_method(&"reset_speed_multipliers"):
		owner_actor.call(&"reset_speed_multipliers")


func reset() -> void:
	_deactivate_current()
	_gained_this_frame.clear()
	_end_of_frame_pending = false


func _sync_active() -> void:
	var current: EnhancementDef = active_definition()
	if current == _active_def:
		return
	_deactivate_current()
	if current != null:
		_active_def = current
		_behaviour = current.instantiate_behaviour()
		_behaviour.setup(self, current)
		_behaviour.on_activated()


func _deactivate_current() -> void:
	if _behaviour != null:
		_behaviour.on_deactivated()
	_behaviour = null
	_active_def = null
	reset_speed_multipliers()


func _record_gain(enemy: Node, record_in_frame: bool) -> void:
	if not _tracked_enemies.has(enemy):
		_tracked_enemies.append(enemy)
	if record_in_frame:
		if not _gained_this_frame.has(enemy):
			_gained_this_frame.append(enemy)
		if not _end_of_frame_pending:
			_end_of_frame_pending = true
			if is_inside_tree():
				call_deferred(&"flush_end_of_frame")


func _stacks_of(enemy: Node) -> EnhancementStacks:
	if enemy == null or not is_instance_valid(enemy):
		return null
	var value: Variant = enemy.get(&"stacks")
	if value is EnhancementStacks:
		return value as EnhancementStacks
	return null


func _max_stacks_for(enemy: Node) -> int:
	var stacks: EnhancementStacks = _stacks_of(enemy)
	if stacks != null and stacks.profile != null:
		return stacks.profile.max_stacks
	return 3
