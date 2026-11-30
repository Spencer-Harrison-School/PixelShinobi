class_name EnemyControl
extends RefCounted
## Crowd control on one enemy: stun and trap timers, how they combine, and tier resistance
## (docs/tech/combat-model.md §1 and §3). Pure: the owner calls tick() every physics frame
## and reads the queries. Hit reactions are not crowd control and live on the enemy.
##
## - A new stun or trap keeps the longer of the remaining and new durations; they never add.
## - Trapped takes priority over Stunned; both timers tick together.
## - Elites take scaled durations, then are immune to new crowd control for a while after
##   all of it ends. Bosses (by default) are immune.

signal changed(state: ControlState)
signal resisted

enum ControlState { FREE, STUNNED, TRAPPED }

var profile: CrowdControlProfile
var tier: EnemyDef.ReactionResistance = EnemyDef.ReactionResistance.WEAK
var stun_remaining: float = 0.0
var trap_remaining: float = 0.0
var immunity_remaining: float = 0.0
var _state: ControlState = ControlState.FREE


func _init(p_profile: CrowdControlProfile = null,
		p_tier: EnemyDef.ReactionResistance = EnemyDef.ReactionResistance.WEAK) -> void:
	profile = p_profile if p_profile != null else CrowdControlProfile.new()
	tier = p_tier


## Returns whether the stun landed. A resisted stun emits `resisted`.
func apply_stun(duration: float) -> bool:
	var scaled: float = _scaled(duration)
	if scaled <= 0.0:
		return false
	stun_remaining = maxf(stun_remaining, scaled)
	_refresh_state()
	return true


## Returns whether the trap landed. A resisted trap emits `resisted`.
func apply_trap(duration: float) -> bool:
	var scaled: float = _scaled(duration)
	if scaled <= 0.0:
		return false
	trap_remaining = maxf(trap_remaining, scaled)
	_refresh_state()
	return true


func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var was_controlled: bool = _state != ControlState.FREE
	stun_remaining = maxf(0.0, stun_remaining - delta)
	trap_remaining = maxf(0.0, trap_remaining - delta)
	immunity_remaining = maxf(0.0, immunity_remaining - delta)
	_refresh_state()
	if was_controlled and _state == ControlState.FREE:
		immunity_remaining = profile.immunity_time(tier)


func control_state() -> ControlState:
	return _state


func is_stunned() -> bool:
	return stun_remaining > 0.0


func is_trapped() -> bool:
	return trap_remaining > 0.0


func is_immune() -> bool:
	return profile.is_immune(tier) or immunity_remaining > 0.0


func can_act() -> bool:
	return _state == ControlState.FREE


func takes_knockback() -> bool:
	return _state != ControlState.TRAPPED


## Reactions always play; inside a trap they play in place without travel.
func reaction_travels() -> bool:
	return _state != ControlState.TRAPPED


## The longest crowd-control time left (for hit-stun holds).
func remaining() -> float:
	return maxf(stun_remaining, trap_remaining)


func clear() -> void:
	stun_remaining = 0.0
	trap_remaining = 0.0
	immunity_remaining = 0.0
	_refresh_state()


func _scaled(duration: float) -> float:
	if not is_finite(duration) or duration <= 0.0:
		return 0.0
	if is_immune():
		resisted.emit()
		return 0.0
	return duration * profile.duration_scale(tier)


func _refresh_state() -> void:
	var next: ControlState = ControlState.FREE
	if trap_remaining > 0.0:
		next = ControlState.TRAPPED
	elif stun_remaining > 0.0:
		next = ControlState.STUNNED
	if next != _state:
		_state = next
		changed.emit(_state)
