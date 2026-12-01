class_name GiantShurikenProjectile
extends NinjaToolProjectile
## A piercing crowd-control throw. The ammo clock owns retirement; this node owns flight,
## wire input, return and damage contacts. Wall stops use the ordinary floor pickup rules.

var _speed: float = 0.0
var _wire_held: bool = false
var _steering: Vector3 = Vector3.ZERO
var _hits: RehitTracker = RehitTracker.new()
var _wire: WireRope
var _hand_anchor: Node3D
var _visual_node: Node3D
var _hand_target: Node3D


func setup(tool: NinjaToolDef, pool: ToolAmmo, item: int, player: PlayerController, aim: Vector3) -> void:
	super.setup(tool, pool, item, player, aim)
	_speed = tool.projectile_speed
	_hits.interval = tool.projectile_rehit_interval


func _ready() -> void:
	super._ready()
	# Placeholder cross silhouette until set_visual() attaches the detached giant_shuriken.glb.
	var cross := MeshInstance3D.new()
	cross.mesh = definition.projectile_mesh
	cross.rotation.y = PI * 0.5
	_mesh.add_child(cross)
	_visual_node = _mesh
	_hand_anchor = Node3D.new()
	_hand_anchor.top_level = true
	add_child(_hand_anchor)
	_hand_anchor.global_position = source.global_position + Vector3.UP * definition.projectile_height
	_hand_target = _resolve_hand_palm()
	_wire = WireRope.new()
	_wire.slack = definition.wire_slack
	_wire.iterations = 20
	_wire.drag = 2.6
	_wire.max_length = definition.projectile_speed * definition.projectile_lifetime * (1.0 + _wire.slack)
	_wire.start_target = _hand_target if _hand_target != null else _hand_anchor
	_wire.end_target = self
	add_child(_wire)
	_wire.set_physics_process(false)
	_wire.visible = false


## T-101: fly the detached giant shuriken flat in the XZ plane (its blades are already in XZ)
## and pin the wire end to its Wire socket.
func set_visual(model: Node3D, _point_forward: bool = true, _spin: float = 0.0) -> void:
	if model == null:
		return
	if _mesh != null:
		_mesh.queue_free()
		_mesh = null
	if model.get_parent() != self:
		model.reparent(self, false)
	model.transform = Transform3D.IDENTITY
	_visual_node = model
	if _wire != null:
		var wire_sock: Node3D = model.find_child("Wire", true, false) as Node3D
		_wire.end_target = wire_sock if wire_sock != null else self


func _resolve_hand_palm() -> Node3D:
	if source == null:
		return null
	var mount: ToolMount = source.get_node_or_null(^"ToolMount") as ToolMount
	if mount == null:
		return null
	return mount.palm(&"Hand_L")


func is_wire_held() -> bool:
	return _wire_held and state == State.FLIGHT


func wire_steering() -> Vector3:
	return _steering if is_wire_held() else Vector3.ZERO


func wire_rope() -> WireRope:
	return _wire


func set_wire_input(held: bool, steering: Vector3) -> void:
	if state != State.FLIGHT or not definition.wire_enabled:
		return
	if held and not _wire_held:
		_wire.restart()
	if _wire_held and not held:
		begin_return()
	_wire_held = held and state == State.FLIGHT
	_steering = steering if _wire_held else Vector3.ZERO


## A bounded turn rate preserves forward momentum, even on a full reversal.
static func steer_direction(current: Vector3, requested: Vector3, turn_rate: float, delta: float) -> Vector3:
	var flat := Vector3(requested.x, 0.0, requested.z)
	if flat.is_zero_approx():
		return current
	var angle: float = current.signed_angle_to(flat.normalized(), Vector3.UP)
	var limit: float = maxf(0.0, turn_rate * delta) * minf(flat.length(), 1.0)
	return current.rotated(Vector3.UP, clampf(angle, -limit, limit)).normalized()


func step(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	if not ammo.is_spent(token) or not is_instance_valid(source) or source.state == PlayerController.State.DEAD:
		ammo.return_item(token)
		queue_free()
		return
	if state == State.FLOOR:
		super.step(delta)
	elif state == State.FLIGHT:
		var flight_delta: float = minf(delta, maxf(0.0, minf(6.0, definition.projectile_lifetime) - _age))
		_age += flight_delta
		direction = steer_direction(direction, _steering, definition.wire_turn_rate, flight_delta)
		var next_speed: float = maxf(0.0, _speed - definition.flight_drag * flight_delta)
		var motion: Vector3 = direction * (_speed + next_speed) * 0.5 * flight_delta
		_speed = next_speed
		_hits.advance(flight_delta)
		var wall: Dictionary = _sweep(JutsuShape.LAYER_WORLD, definition.world_radius, motion)
		if not wall.is_empty():
			motion *= wall["fraction"]
		_damage_along(motion)
		global_position += motion
		if not wall.is_empty():
			state = State.FLOOR
			_wire_held = false
		elif _age >= minf(6.0, definition.projectile_lifetime) or _speed <= definition.minimum_flight_speed:
			begin_return()
	elif state == State.RETURN:
		var destination: Vector3 = source.global_position + Vector3.UP * definition.projectile_height
		var offset: Vector3 = destination - global_position
		var distance: float = definition.return_speed * delta
		if offset.length() <= maxf(definition.pickup_radius, distance):
			ammo.return_item(token)
			if source.has_method(&"on_giant_shuriken_caught"):
				source.on_giant_shuriken_caught()
			queue_free()
			return
		# Recall is retrieval, with no new damage or steering during the catch.
		global_position += offset.normalized() * distance
	if _visual_node != null and is_instance_valid(_visual_node):
		_visual_node.rotate_y(_speed * delta)
	_hand_anchor.global_position = source.global_position + Vector3.UP * definition.projectile_height
	if _hand_target == null or not is_instance_valid(_hand_target):
		_hand_target = _resolve_hand_palm()
		_wire.start_target = _hand_target if _hand_target != null else _hand_anchor
	_wire.visible = (_wire_held and state == State.FLIGHT) or state == State.RETURN
	if _wire.visible:
		if state == State.RETURN:
			# Tight, low-slack pullback wire during return.
			_wire.reel_out = false
			var a_pos: Vector3 = _wire.start_target.global_position if _wire.start_target != null else _hand_anchor.global_position
			var b_pos: Vector3 = _wire.end_target.global_position if _wire.end_target != null else global_position
			_wire.solver.set_length(clampf(a_pos.distance_to(b_pos) * (1.0 + definition.wire_slack), _wire.min_length, _wire.max_length))
		else:
			_wire.reel_out = true
		_wire._physics_process(delta)


func begin_return() -> void:
	if state != State.FLIGHT:
		return
	state = State.RETURN
	_wire_held = false
	_steering = Vector3.ZERO


func _damage_along(motion: Vector3) -> void:
	# A capsule covers the entire swept segment, including initial overlaps. Unlike a
	# single-contact cast, it finds every enemy in a crowd without stopping the throw.
	var shape := CapsuleShape3D.new()
	shape.radius = definition.enemy_radius
	shape.height = motion.length() + shape.radius * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var orientation: Basis = Basis(Quaternion(Vector3.UP, motion.normalized())) if not motion.is_zero_approx() else Basis.IDENTITY
	query.transform = Transform3D(orientation, global_position + motion * 0.5)
	query.collision_mask = JutsuShape.LAYER_ENEMIES
	for contact: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 64):
		var enemy: Node3D = contact["collider"] as Node3D
		if enemy == null or not enemy.has_method("take_hit") or _enemy_occluded(enemy):
			continue
		if _hits.try_hit(enemy.get_instance_id()):
			source.deliver_tool_projectile_hit(definition, enemy, direction, enemy.global_position + Vector3.UP * definition.projectile_height, attack_id)
