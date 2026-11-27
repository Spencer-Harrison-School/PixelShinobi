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


static func query_enemies(space_state: PhysicsDirectSpaceState3D, origin: Vector3, aim: Vector3,
		move: TaijutsuMove, exclude: Array[RID] = []) -> Array[Node3D]:
	var hits: Array[Node3D] = []
	if space_state == null or move == null:
		return hits
	var shape := BoxShape3D.new()
	shape.size = move.hitbox_size
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = hitbox_transform(origin, aim, move)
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


static func deliver_move_hit(move: TaijutsuMove, nature: Nature, target: Node3D, aim: Vector3,
		source: Node, world_parent: Node = null) -> void:
	if move == null or target == null or not target.has_method("take_hit"):
		return
	var flat_dir: Vector3 = Vector3(aim.x, 0.0, aim.z)
	if flat_dir.is_zero_approx():
		flat_dir = target.global_position - (source.global_position if source is Node3D else Vector3.ZERO)
		flat_dir.y = 0.0
	var dir: Vector3 = flat_dir.normalized() if not flat_dir.is_zero_approx() else Vector3.FORWARD

	if move.is_finisher and nature != null:
		var verbs: VerbProfile = NatureVerbs.for_finisher(nature)
		NatureVerbs.deliver(verbs, move.damage, target, dir, source, move.knockback)
		if world_parent != null:
			GroundPatch.spawn(world_parent, verbs, target.global_position, source)
		return

	var statuses: Array[Dictionary] = []
	if move.stagger_time > 0.0:
		statuses.append(StatusSet.stunned(move.stagger_time))
	var push: Vector3 = dir * move.knockback
	var hit: Dictionary = Hit.make(move.damage, push, statuses, source, Element.Kind.NONE, target.global_position)
	target.call("take_hit", hit)
