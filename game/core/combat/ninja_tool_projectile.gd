class_name NinjaToolProjectile
extends Node3D
## Swept, two-volume collision prevents fast throws tunnelling or snagging on corners.
## Flight -> stuck / floor pickup. The pure ammo clock owns the item's lifetime.

enum State { FLIGHT, STUCK, FLOOR, RETURN }

var definition: NinjaToolDef
var ammo: ToolAmmo
var token: int = -1
var source: PlayerController
var direction: Vector3 = Vector3.FORWARD
var state: State = State.FLIGHT
var attack_id: int = 0
var _age: float = 0.0
var _host: Node3D
var _host_offset: Vector3
var _mesh: MeshInstance3D
var _visual: Node3D
var _visual_spin: float = 0.0
var _kunai_wire: WireRope
var _kunai_hand_anchor: Node3D


func setup(tool: NinjaToolDef, pool: ToolAmmo, item: int, player: PlayerController, aim: Vector3) -> void:
	definition = tool
	ammo = pool
	token = item
	source = player
	direction = aim.normalized()
	attack_id = Hit.next_attack_id()


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = definition.projectile_mesh
	add_child(_mesh)
	look_at(global_position + direction, Vector3.UP)
	if definition != null and definition.kunai_wire_pull and not (self is GiantShurikenProjectile):
		_setup_kunai_wire()


func _setup_kunai_wire() -> void:
	_kunai_hand_anchor = Node3D.new()
	_kunai_hand_anchor.top_level = true
	add_child(_kunai_hand_anchor)
	if is_instance_valid(source):
		_kunai_hand_anchor.global_position = source.global_position + Vector3.UP * definition.projectile_height
	var palm: Node3D = _resolve_source_palm()
	_kunai_wire = WireRope.new()
	_kunai_wire.slack = definition.wire_slack
	_kunai_wire.iterations = 18
	_kunai_wire.max_length = maxf(18.0, definition.projectile_speed * definition.projectile_lifetime * 1.25)
	_kunai_wire.start_target = palm if palm != null else _kunai_hand_anchor
	_kunai_wire.end_target = self
	add_child(_kunai_wire)
	_kunai_wire.set_physics_process(false)
	_kunai_wire.visible = true


func _resolve_source_palm() -> Node3D:
	if not is_instance_valid(source):
		return null
	var mount: ToolMount = source.get_node_or_null(^"ToolMount") as ToolMount
	return mount.palm(&"Hand_L") if mount != null else null


func kunai_wire() -> WireRope:
	return _kunai_wire


func stuck_host() -> Node3D:
	return _host if state == State.STUCK and is_instance_valid(_host) and not _host.is_queued_for_deletion() else null


## T-097: fly the real tool model (taken from the hand by ToolMount.detach) instead of the
## placeholder mesh. Point-first models turn their blade (+Y) along the flight (-Z); flat ones
## (shuriken) lie level and spin about their own +Y at `spin` rad/s while flying (T-099).
func set_visual(model: Node3D, point_forward: bool = true, spin: float = 0.0) -> void:
	if model == null:
		return
	if _mesh != null:
		_mesh.queue_free()
		_mesh = null
	if model.get_parent() != self:
		model.reparent(self, false)
	model.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) if point_forward else Basis(), Vector3.ZERO)
	_visual = model
	_visual_spin = spin
	if _kunai_wire != null:
		var wire_sock: Node3D = model.find_child("Wire", true, false) as Node3D
		_kunai_wire.end_target = wire_sock if wire_sock != null else self


func step(delta: float) -> void:
	if not ammo.is_spent(token) or not is_instance_valid(source) or source.state == PlayerController.State.DEAD:
		ammo.return_item(token)
		queue_free()
		return
	match state:
		State.FLIGHT:
			var flight_delta: float = minf(delta, maxf(0.0, definition.projectile_lifetime - _age))
			_age += flight_delta
			if _visual != null and _visual_spin != 0.0:
				_visual.rotate_object_local(Vector3.UP, _visual_spin * flight_delta)
			var motion: Vector3 = direction * definition.projectile_speed * flight_delta
			var world_hit: Dictionary = _sweep(JutsuShape.LAYER_WORLD, definition.world_radius, motion)
			var enemy_hit: Dictionary = _sweep(JutsuShape.LAYER_ENEMIES, definition.enemy_radius, motion)
			if not enemy_hit.is_empty() and _enemy_occluded(enemy_hit["collider"] as Node3D):
				enemy_hit = {}
			# A world obstruction always wins ties; enemies behind walls cannot be hit.
			if not world_hit.is_empty() and (enemy_hit.is_empty() or world_hit["fraction"] <= enemy_hit["fraction"]):
				global_position += motion * world_hit["fraction"]
				state = State.FLOOR
			elif not enemy_hit.is_empty():
				global_position += motion * enemy_hit["fraction"]
				stick_in(enemy_hit["collider"] as Node3D)
			else:
				global_position += motion
				if _age >= definition.projectile_lifetime:
					state = State.FLOOR
		State.STUCK:
			if not is_instance_valid(_host):
				ammo.return_item(token)
				queue_free()
			else:
				global_position = _host.to_global(_host_offset)
		State.FLOOR:
			global_position.y = move_toward(global_position.y, definition.floor_height, definition.fall_speed * delta)
			var offset: Vector3 = source.global_position - global_position
			offset.y = 0.0
			if offset.length() <= definition.pickup_radius:
				ammo.return_item(token)
				queue_free()
			elif offset.length() <= definition.pickup_pull_radius:
				# Pull only along a clear path, so pickups never pass through a wall.
				var pull: Vector3 = offset.normalized() * minf(offset.length(), definition.pickup_pull_speed * delta)
				if _sweep(JutsuShape.LAYER_WORLD, definition.world_radius, pull).is_empty():
					global_position += pull
	if _kunai_wire != null:
		if _kunai_hand_anchor != null and is_instance_valid(source):
			_kunai_hand_anchor.global_position = source.global_position + Vector3.UP * definition.projectile_height
		var palm: Node3D = _resolve_source_palm()
		if palm != null:
			_kunai_wire.start_target = palm
		_kunai_wire.visible = state in [State.FLIGHT, State.STUCK, State.FLOOR]
		if _kunai_wire.visible:
			_kunai_wire._physics_process(delta)


func stick_in(enemy: Node3D) -> void:
	if enemy == null or not enemy.has_method("take_hit"):
		state = State.FLOOR
		return
	state = State.STUCK
	_host = enemy
	_host_offset = enemy.to_local(global_position)
	ToolStuckItems.attach(enemy, ammo, token, attack_id)
	source.deliver_tool_projectile_hit(definition, enemy, direction, global_position, attack_id)


func _sweep(mask: int, radius: float, motion: Vector3) -> Dictionary:
	var shape := SphereShape3D.new()
	shape.radius = maxf(0.001, radius)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = mask
	query.exclude = [source.get_rid()]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# cast_motion ignores initial overlaps: explicitly handle point-blank throws first.
	var initial: Array[Dictionary] = space.intersect_shape(query, 1)
	if not initial.is_empty():
		return {"fraction": 0.0, "collider": initial[0]["collider"]}
	query.motion = motion
	var fractions: PackedFloat32Array = space.cast_motion(query)
	if fractions.is_empty() or fractions[0] >= 1.0:
		return {}
	query.transform.origin += motion * minf(1.0, fractions[1] + 0.0001)
	query.motion = Vector3.ZERO
	var contacts: Array[Dictionary] = space.intersect_shape(query, 1)
	if contacts.is_empty():
		return {}
	return {"fraction": fractions[0], "collider": contacts[0]["collider"]}


func _enemy_occluded(enemy: Node3D) -> bool:
	if enemy == null:
		return true
	# The generous enemy sphere can touch through a thin wall before the small world
	# sphere reaches it. Require a clear line to the target as well as comparing sweeps.
	var target: Vector3 = enemy.global_position
	target.y = global_position.y
	var ray := PhysicsRayQueryParameters3D.create(global_position, target, JutsuShape.LAYER_WORLD, [source.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
