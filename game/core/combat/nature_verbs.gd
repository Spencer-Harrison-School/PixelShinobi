class_name NatureVerbs
extends RefCounted
## The single place where a nature turns into behavior (docs/design/01-combat-and-magic.md §4).
## Shapes and taijutsu finishers both call it; neither ever branches on a specific nature.
##
## Typical use from a shape:
##   var verbs := NatureVerbs.for_cast(cast)
##   NatureVerbs.deliver(verbs, cast.stats().damage, enemy, dir, cast.caster)
##   GroundPatch.spawn(parent, verbs, impact_point, cast.caster)
## From a taijutsu finisher:
##   var verbs := NatureVerbs.for_finisher(nature)
##   NatureVerbs.deliver(verbs, move.damage, enemy, dir, player, move.knockback)


## Resolves a nature's verbs. `jutsu` applies its nature_overrides for this nature. `scale`
## (finishers) shrinks the verbs' reach: durations, radii, knockback and on-hit target count.
## Damage rates (damage_multiplier, burn and ground dps) and slow strength are not scaled.
static func resolve(nature: Nature, jutsu: JutsuDef = null, scale: float = 1.0) -> VerbProfile:
	var p := VerbProfile.new()
	if nature == null:
		return p
	p.nature_id = nature.id
	p.element = nature.element
	p.effect_color = nature.effect_color
	for field: String in VerbProfile.FIELDS:
		p.set(field, nature.get(field))
	if jutsu != null and jutsu.nature_overrides.has(nature.id):
		var overrides: Dictionary = jutsu.nature_overrides[nature.id]
		for field: String in overrides:
			if field in VerbProfile.FIELDS:
				p.set(field, overrides[field])
			else:
				push_warning("%s: unknown nature override '%s'" % [jutsu.id, field])
	if not is_equal_approx(scale, 1.0):
		_scale(p, scale)
	return p


static func for_cast(cast: JutsuCast) -> VerbProfile:
	var p: VerbProfile = resolve(cast.nature, cast.jutsu)
	p.is_jutsu = true
	return p


static func for_finisher(nature: Nature) -> VerbProfile:
	return resolve(nature, null, nature.finisher_scale if nature else 1.0)


static func _scale(p: VerbProfile, k: float) -> void:
	p.burn_duration *= k
	p.knockback *= k
	p.slow_duration *= k
	p.stun_duration *= k
	p.ground_effect_radius *= k
	p.ground_effect_duration *= k
	p.on_hit_radius *= k
	p.soak_duration *= k
	if p.on_hit_max_targets > 0:
		p.on_hit_max_targets = maxi(1, roundi(p.on_hit_max_targets * k))


## The hit for a direct strike. `direction` is the push direction (flattened and normalized
## here); `extra_knockback` adds the shape's or move's own knockback on top of the nature's.
static func make_hit(p: VerbProfile, base_damage: float, direction: Vector3,
		source: Node = null, position: Vector3 = Vector3.ZERO,
		extra_knockback: float = 0.0) -> Dictionary:
	var flat := Vector3(direction.x, 0.0, direction.z)
	var push := flat.normalized() * (p.knockback + extra_knockback) if flat.length_squared() > 0.0 else Vector3.ZERO
	var hit_class: Hit.HitClass = Hit.HitClass.JUTSU if p.is_jutsu else Hit.HitClass.DIRECT
	return Hit.make(base_damage * p.damage_multiplier, push, p.statuses(), source, p.element, position, hit_class)


## The hit an on-hit effect passes to a secondary target.
## SPREAD passes the burn only (no direct damage); CHAIN passes the full hit, minus knockback.
## SOAK has no secondary targets (it soaks the primary through statuses()).
## Secondary hits are after-effects: they never add stacks or trigger enhancements.
static func make_secondary_hit(p: VerbProfile, base_damage: float, source: Node = null,
		position: Vector3 = Vector3.ZERO) -> Dictionary:
	match p.on_hit:
		Nature.OnHit.SPREAD:
			var burn: Array[Dictionary] = []
			if p.burn_dps > 0.0 and p.burn_duration > 0.0:
				burn.append(StatusSet.burning(p.burn_duration, p.burn_dps))
			return Hit.make(0.0, Vector3.ZERO, burn, source, p.element, position, Hit.HitClass.AFTER_EFFECT)
		Nature.OnHit.CHAIN:
			return Hit.make(base_damage * p.damage_multiplier, Vector3.ZERO, p.statuses(), source,
					p.element, position, Hit.HitClass.AFTER_EFFECT)
	return {}


## Pure: which of `positions` an on-hit effect reaches, as indices in order. `primary` is the
## index of the target that was hit (-1 if it isn't in the list).
## SPREAD: the nearest within on_hit_radius of the hit point. CHAIN: hops from target to the
## nearest unvisited one within on_hit_radius of the last. Both stop at on_hit_max_targets.
static func on_hit_targets(p: VerbProfile, hit_position: Vector3, primary: int,
		positions: Array[Vector3]) -> Array[int]:
	var out: Array[int] = []
	if p.on_hit_max_targets <= 0 or p.on_hit_radius <= 0.0:
		return out
	if p.on_hit != Nature.OnHit.SPREAD and p.on_hit != Nature.OnHit.CHAIN:
		return out
	var used: Dictionary[int, bool] = {}
	if primary >= 0:
		used[primary] = true
	var from := hit_position
	while out.size() < p.on_hit_max_targets:
		var best: int = -1
		var best_d: float = p.on_hit_radius * p.on_hit_radius
		for i in positions.size():
			if used.has(i):
				continue
			var d := from.distance_squared_to(positions[i])
			if d <= best_d:
				best = i
				best_d = d
		if best < 0:
			break
		out.append(best)
		used[best] = true
		if p.on_hit == Nature.OnHit.CHAIN:
			from = positions[best]
	return out


## Hits `target` and runs the on-hit effect on the others. `others` defaults to the
## `enemies` group. Targets need a take_hit(hit: Dictionary) method.
static func deliver(p: VerbProfile, base_damage: float, target: Node3D, direction: Vector3,
		source: Node = null, extra_knockback: float = 0.0,
		others: Array[Node3D] = [], secondary_damage_scale: float = 1.0, metadata: Dictionary = {}) -> void:
	if target == null or not target.has_method("take_hit"):
		return
	var at := target.global_position
	var primary_hit: Dictionary = make_hit(p, base_damage, direction, source, at, extra_knockback)
	primary_hit.merge(metadata, true)
	target.take_hit(primary_hit)
	# Melee's contact feedback owns infused strikes. Periodic patches and
	# secondary nature effects do not pass through this primary-contact hook.
	if p.is_jutsu and Hit.damage_of(primary_hit) > 0.0 and is_instance_valid(source) and source.has_method(&"apply_jutsu_contact_slowdown"):
		source.call(&"apply_jutsu_contact_slowdown", target)
	if p.on_hit != Nature.OnHit.SPREAD and p.on_hit != Nature.OnHit.CHAIN:
		return
	var pool: Array[Node3D] = others.duplicate()
	if pool.is_empty() and target.is_inside_tree():
		for n in target.get_tree().get_nodes_in_group(&"enemies"):
			if n is Node3D and n != target:
				pool.append(n)
	var positions: Array[Vector3] = []
	for n in pool:
		positions.append(n.global_position)
	var secondary := make_secondary_hit(p, base_damage * secondary_damage_scale, source, at)
	for i in on_hit_targets(p, at, pool.find(target), positions):
		if pool[i].has_method("take_hit"):
			pool[i].take_hit(secondary.duplicate(true))


static func for_infusion(nature: Nature, strength: float, jutsu: JutsuDef = null) -> VerbProfile:
	var k: float = clampf(strength, 0.0, 1.0)
	var p: VerbProfile = resolve(nature, jutsu, k)
	p.damage_multiplier = 1.0
	p.burn_dps *= k
	p.ground_effect_dps *= k
	p.slow_amount *= k
	return p
