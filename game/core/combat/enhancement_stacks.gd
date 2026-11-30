class_name EnhancementStacks
extends RefCounted
## One enemy's enhancement stacks (docs/tech/combat-model.md §4). Pure: the enemy calls
## tick() with its own clock and register_hit() while resolving a hit.
##
## - Only direct and jutsu hits can be enhancement hits; after-effects never are.
## - One attack instance counts as an enhancement hit on this enemy at most once per
##   profile.enhancement_hit_interval.
## - A gain adds 1. Reaching max_stacks emits paid_off and resets to 0.
## - All stacks drop off together `decay` seconds after the last gain.

signal gained(stack_id: StringName, count: int)
signal paid_off(stack_id: StringName)
signal decayed(stack_id: StringName)

var profile: EnhancementStackProfile
var stack_id: StringName = &""
var count: int = 0
var color: Color = Color.WHITE
var decay_remaining: float = 0.0
var _time: float = 0.0
## attack_id -> time of its last enhancement hit on this enemy
var _last_enhancement_hit: Dictionary[int, float] = {}


func _init(p_profile: EnhancementStackProfile = null) -> void:
	profile = p_profile if p_profile != null else EnhancementStackProfile.new()


func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	_time += delta
	if count > 0:
		decay_remaining = maxf(0.0, decay_remaining - delta)
		if decay_remaining <= 0.0:
			var id: StringName = stack_id
			count = 0
			decayed.emit(id)


## Decides whether `hit` is an enhancement hit (and records it). Attack id 0 means "no
## instance": every such direct or jutsu hit counts.
func is_enhancement_hit(hit: Dictionary) -> bool:
	if not Hit.feeds_enhancements(hit):
		return false
	var attack_id: int = Hit.attack_id_of(hit)
	if attack_id != 0 and _last_enhancement_hit.has(attack_id):
		if _time - _last_enhancement_hit[attack_id] < profile.enhancement_hit_interval:
			return false
	if attack_id != 0:
		_last_enhancement_hit[attack_id] = _time
	return true


## Adds one stack of `id`. Returns true if this gain paid off (and reset to 0).
func gain(id: StringName, decay: float = -1.0, pip_color: Color = Color.WHITE) -> bool:
	if id == &"":
		return false
	if id != stack_id:
		stack_id = id
		count = 0
	color = pip_color
	count += 1
	decay_remaining = decay if is_finite(decay) and decay > 0.0 else profile.default_decay_time
	gained.emit(stack_id, count)
	if count >= profile.max_stacks:
		count = 0
		decay_remaining = 0.0
		paid_off.emit(stack_id)
		return true
	return false


## Handles steps 3 of resolution for `hit`: decides the enhancement hit and adds the hit's
## stack if it carries one. Returns { enhancement_hit, gained, paid_off, count }.
func register_hit(hit: Dictionary) -> Dictionary:
	var result := {
		HitResolution.ENHANCEMENT_HIT: false,
		HitResolution.GAINED: false,
		HitResolution.PAID_OFF: false,
		HitResolution.STACKS: count,
	}
	if not is_enhancement_hit(hit):
		return result
	result[HitResolution.ENHANCEMENT_HIT] = true
	var id: StringName = hit.get(Hit.STACK, &"")
	if id != &"":
		result[HitResolution.GAINED] = true
		result[HitResolution.PAID_OFF] = gain(id, float(hit.get(Hit.STACK_DECAY, -1.0)),
			hit.get(Hit.STACK_COLOR, Color.WHITE))
		result[HitResolution.STACKS] = count
	return result


func clear() -> void:
	count = 0
	decay_remaining = 0.0
	_last_enhancement_hit.clear()
