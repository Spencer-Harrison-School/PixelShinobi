class_name HitResolution
extends RefCounted
## Shared pieces of the hit-resolution order (docs/tech/combat-model.md §2). Every enemy
## resolves a hit in this order, then reports the result to the hit's source:
##
##   1 gate (dead targets ignore hits)   5 chakra flow (attacker side, direct hits only)
##   2 damage (may kill)                 6 hit reaction and knockback
##   3 stacks (enhancement hits only)    7 crowd control and statuses
##   4 enhancement triggers (attacker)   8 stuck items return (direct and jutsu)
##
## A killing hit still runs 3, 4 and 8; the enemy clears its stacks after reporting.

## Keys of the result dictionary passed to on_hit_resolved().
const KILLED := "killed"
const HIT_CLASS := "hit_class"
const ENHANCEMENT_HIT := "enhancement_hit"
const GAINED := "gained"
const PAID_OFF := "paid_off"
const STACKS := "stacks"
const STACK_ID := "stack_id"
const CONTROL := "control"


## Calls `source.on_hit_resolved(enemy, hit, result)` when the source has it. Attackers
## receive their own results here; nothing needs to connect to enemies.
static func report(enemy: Node, hit: Dictionary, result: Dictionary) -> void:
	var source: Variant = hit.get(Hit.SOURCE)
	if source is Object and is_instance_valid(source) and (source as Object).has_method(&"on_hit_resolved"):
		(source as Object).call(&"on_hit_resolved", enemy, hit, result)
	ToolStuckItems.resolve(enemy, hit, result)


## Applies the hit's crowd-control statuses (stun, trap) to `control` and the rest to
## `statuses` (step 7). Returns whether any crowd control was resisted.
static func apply_statuses(hit: Dictionary, statuses: StatusSet, control: EnemyControl) -> bool:
	var resisted: bool = false
	for status: Dictionary in Hit.statuses_of(hit):
		var id: StringName = status.get(StatusSet.ID, &"")
		var duration: float = float(status.get(StatusSet.DURATION, 0.0))
		match id:
			StatusSet.STUNNED:
				if not control.apply_stun(duration):
					resisted = true
			StatusSet.TRAPPED:
				if not control.apply_trap(duration):
					resisted = true
			_:
				statuses.apply(status)
	return resisted
