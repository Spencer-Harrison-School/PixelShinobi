class_name MeleeHitbox
extends RefCounted
## Stateless 3D melee hitbox query and hit-delivery helpers for taijutsu moves.
## Queries collision layer 3 (enemies) using TaijutsuMove's box size/offset oriented along aim.

const ENEMIES_LAYER_MASK := 1 << 2 # Collision layer 3: enemies.


static func hitbox_transform(origin: Vector3, aim: Vector3, move: TaijutsuMove) -> Transform3D:
	var flat_aim: Vector3 = Vector3(aim.x, 0.0, aim.z)
	if flat_aim.is_zero_approx():
		flat_aim = Vector3.FORWARD
	else:
		flat_aim = flat_aim.normalized()
	# TaijutsuMove.hitbox_offset uses local -Z forward.
	var basis: Basis = Basis.looking_at(flat_aim, Vector3.UP)
	var world_pos: Vector3 = origin + basis * move.hitbox_offset
	return Transform3D(basis, world_pos)


## T-065: every box a move strikes with, as {transform, size}. The primary box comes first and
## follows `contact_position` (the striking bone) when it's finite; extra boxes stay fixed to
## the strike direction. `size_scale` grows every box about its center (player generosity).
static func move_boxes(origin: Vector3, aim: Vector3, move: TaijutsuMove,
		contact_position: Vector3 = Vector3.INF, size_scale: float = 1.0) -> Array[Dictionary]:
	var boxes: Array[Dictionary] = []
	if move == null:
		return boxes
	var scale: float = maxf(size_scale, 0.0)
	var primary: Transform3D = hitbox_transform(origin, aim, move)
	if contact_position.is_finite():
		primary.origin = contact_position
	boxes.append({"transform": primary, "size": move.hitbox_size * scale})
	for local: AABB in move.extra_hitboxes:
		var xform: Transform3D = Transform3D(primary.basis, origin + primary.basis * local.get_center())
		boxes.append({"transform": xform, "size": local.size.abs() * scale})
	return boxes


## T-110: the move's air-pressure lane as {transform, size}, or {} for a limb-only move. It runs
## along `aim` from move.pressure_start to `reach` ahead of `strike_origin` (the feet where the
## strike started), capped at the authored pressure_reach. It is never scaled, so its far face
## is exactly the reach: an enemy whose center stands there is still overlapped by its body.
static func pressure_box(strike_origin: Vector3, aim: Vector3, move: TaijutsuMove, reach: float = -1.0) -> Dictionary:
	if move == null or not move.has_pressure():
		return {}
	var far: float = move.pressure_reach if reach < 0.0 else minf(reach, move.pressure_reach)
	var length: float = far - move.pressure_start
	if length <= 0.01:
		return {}
	var basis: Basis = hitbox_transform(strike_origin, aim, move).basis
	var height: float = move.pressure_height.y - move.pressure_height.x
	var center: Vector3 = Vector3(0.0, move.pressure_height.x + height * 0.5, -(move.pressure_start + length * 0.5))
	return {"transform": Transform3D(basis, strike_origin + basis * center),
		"size": Vector3(move.pressure_width, height, length)}


static func query_enemies(space_state: PhysicsDirectSpaceState3D, origin: Vector3, aim: Vector3,
		move: TaijutsuMove, exclude: Array[RID] = [], contact_position: Vector3 = Vector3.INF,
		size_scale: float = 1.0) -> Array[Node3D]:
	if move == null:
		return [] as Array[Node3D]
	return query_boxes(space_state, move_boxes(origin, aim, move, contact_position, size_scale), exclude)


## Enemies (each once) overlapping any of `boxes` ({transform, size}).
static func query_boxes(space_state: PhysicsDirectSpaceState3D, boxes: Array[Dictionary],
		exclude: Array[RID] = []) -> Array[Node3D]:
	var hits: Array[Node3D] = []
	if space_state == null:
		return hits
	for box: Dictionary in boxes:
		if box.is_empty():
			continue
		var shape := BoxShape3D.new()
		shape.size = box["size"]
		var params := PhysicsShapeQueryParameters3D.new()
		params.shape = shape
		params.transform = box["transform"]
		params.collision_mask = ENEMIES_LAYER_MASK
		params.collide_with_bodies = true
		params.collide_with_areas = false
		params.exclude = exclude
		for entry: Dictionary in space_state.intersect_shape(params, 32):
			var collider: Object = entry.get("collider")
			if collider is Node3D and collider.has_method("take_hit"):
				var target: Node3D = collider as Node3D
				if not hits.has(target):
					hits.append(target)
	return hits


static func deliver_move_hit(move: TaijutsuMove, _nature: Nature, target: Node3D, aim: Vector3,
		source: Node, _world_parent: Node = null, contact_position: Vector3 = Vector3.INF, infusion: InfusionState = null,
		attack_id: int = 0, enhancement: EnhancementDef = null) -> void:
	if move == null or target == null or not target.has_method("take_hit"):
		return
	var flat_dir: Vector3 = Vector3(aim.x, 0.0, aim.z)
	if flat_dir.is_zero_approx():
		flat_dir = target.global_position - (source.global_position if source is Node3D else Vector3.ZERO)
		flat_dir.y = 0.0
	var dir: Vector3 = flat_dir.normalized() if not flat_dir.is_zero_approx() else Vector3.FORWARD

	var statuses: Array[Dictionary] = []
	var push: Vector3 = dir * move.knockback if move.reaction < 0 else Vector3.ZERO
	var at: Vector3 = contact_position if contact_position.is_finite() else target.global_position + Vector3.UP * 0.9
	var hit: Dictionary = Hit.make(move.damage, push, statuses, source, Element.Kind.NONE, at,
		Hit.HitClass.DIRECT, attack_id)
	hit[Hit.DIRECTION] = dir
	hit[Hit.STRENGTH] = 1.0 if move.input == TaijutsuStyle.ComboInput.HEAVY else 0.0
	hit[Hit.CONTACT_FAMILY] = move.contact_family
	if move.reaction >= 0:
		hit[Hit.REACTION] = move.reaction
		hit[Hit.TRANSLATION] = move.hit_translation
	if enhancement != null and enhancement.is_valid():
		hit[Hit.STACK] = enhancement.stack_id
		hit[Hit.STACK_DECAY] = enhancement.decay_time
		hit[Hit.STACK_COLOR] = enhancement.pip_color
	if infusion != null and infusion.is_active():
		var verbs: VerbProfile = NatureVerbs.for_infusion(infusion.nature, infusion.definition.effect_strength)
		var metadata: Dictionary = {Hit.DIRECTION: dir, Hit.STRENGTH: hit[Hit.STRENGTH], Hit.CONTACT_FAMILY: move.contact_family, Hit.POSITION: at,
			Hit.HIT_CLASS: Hit.HitClass.DIRECT, Hit.ATTACK_ID: attack_id}
		if hit.has(Hit.REACTION):
			metadata[Hit.REACTION] = move.reaction
			metadata[Hit.TRANSLATION] = move.hit_translation
		if enhancement != null and enhancement.is_valid():
			metadata[Hit.STACK] = enhancement.stack_id
			metadata[Hit.STACK_DECAY] = enhancement.decay_time
			metadata[Hit.STACK_COLOR] = enhancement.pip_color
		var extra_push: float = move.knockback if move.reaction < 0 else 0.0
		NatureVerbs.deliver(verbs, move.damage, target, dir, source, extra_push, [], infusion.definition.effect_strength, metadata)
		if _world_parent != null:
			GroundPatch.spawn(_world_parent, verbs, Vector3(at.x, target.global_position.y, at.z), source)
	else:
		target.call("take_hit", hit)
