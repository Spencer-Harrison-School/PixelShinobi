class_name StatusSet
extends RefCounted
## The statuses on one actor (burning, soaked, slowed, stunned). Pure: the owner calls
## apply_hit() from take_hit() and tick() every physics frame, then applies the returned
## damage and reads move_speed_factor() / is_stunned().
##
## A status is a Dictionary: { "id": StringName, "duration": float, "dps": float, "amount": float }.
## Stacking: the same status never stacks in intensity. Re-applying it keeps the longer of the
## remaining and new durations, and the stronger dps / amount.

signal status_added(id: StringName)
signal status_expired(id: StringName)

const BURNING := &"burning"
const SOAKED := &"soaked"
const SLOWED := &"slowed"
const STUNNED := &"stunned"

const ID := "id"
const DURATION := "duration"
const DPS := "dps"
const AMOUNT := "amount"

## id -> { "remaining": float, "dps": float, "amount": float }
var _active: Dictionary[StringName, Dictionary] = {}


static func make(id: StringName, duration: float, dps: float = 0.0, amount: float = 0.0) -> Dictionary:
	return { ID: id, DURATION: duration, DPS: dps, AMOUNT: amount }


static func burning(duration: float, dps: float) -> Dictionary:
	return make(BURNING, duration, dps)


static func soaked(duration: float) -> Dictionary:
	return make(SOAKED, duration)


static func slowed(duration: float, amount: float) -> Dictionary:
	return make(SLOWED, duration, 0.0, amount)


static func stunned(duration: float) -> Dictionary:
	return make(STUNNED, duration)


func apply(status: Dictionary) -> void:
	var id: StringName = status.get(ID, &"")
	var duration: float = status.get(DURATION, 0.0)
	if id == &"" or duration <= 0.0:
		return
	var dps: float = status.get(DPS, 0.0)
	var amount: float = status.get(AMOUNT, 0.0)
	if _active.has(id):
		var s: Dictionary = _active[id]
		s.remaining = maxf(s.remaining, duration)
		s.dps = maxf(s.dps, dps)
		s.amount = maxf(s.amount, amount)
		return
	_active[id] = { "remaining": duration, "dps": dps, "amount": amount }
	status_added.emit(id)


func apply_hit(hit: Dictionary) -> void:
	for s: Dictionary in Hit.statuses_of(hit):
		apply(s)


## Advances every status by delta seconds and returns the damage-over-time dealt in that time.
## Statuses that run out are removed (status_expired fires after the damage is counted).
func tick(delta: float) -> float:
	var damage: float = 0.0
	var expired: Array[StringName] = []
	for id: StringName in _active:
		var s: Dictionary = _active[id]
		var step: float = minf(delta, s.remaining)
		damage += s.dps * step
		s.remaining -= delta
		if s.remaining <= 0.0:
			expired.append(id)
	for id in expired:
		_active.erase(id)
		status_expired.emit(id)
	return damage


func has(id: StringName) -> bool:
	return _active.has(id)


func remaining(id: StringName) -> float:
	return _active[id].remaining if _active.has(id) else 0.0


func dps(id: StringName) -> float:
	return _active[id].dps if _active.has(id) else 0.0


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_active.keys())
	return out


func is_stunned() -> bool:
	return has(STUNNED)


## Multiply move speed by this: 0 while stunned, else 1 minus the slow amount.
func move_speed_factor() -> float:
	if is_stunned():
		return 0.0
	return 1.0 - clampf(_active[SLOWED].amount, 0.0, 1.0) if has(SLOWED) else 1.0


func clear() -> void:
	var ids_now := ids()
	_active.clear()
	for id in ids_now:
		status_expired.emit(id)
