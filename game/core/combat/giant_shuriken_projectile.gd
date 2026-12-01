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


func setup(tool: NinjaToolDef, pool: ToolAmmo, item: int, player: PlayerController, aim: Vector3) -> void:
	super.setup(tool, pool, item, player, aim)
	_speed = tool.projectile_speed
	_hits.interval = tool.projectile_rehit_interval


func _ready() -> void:
	super._ready()
	# Placeholder cross silhouette; authored model/hand sockets belong to the rig tickets.
	var cross := MeshInstance3D.new()
	cross.mesh = definition.projectile_mesh
	cross.rotation.y = PI * 0.5
	_mesh.add_child(cross)
	_hand_anchor = Node3D.new()
	_hand_anchor.top_level = true
	add_child(_hand_anchor)
	_hand_anchor.global_position = source.global_position + Vector3.UP * definition.projectile_height
	_wire = WireRope.new()
	_wire.max_length = definition.projectile_speed * definition.projectile_lifetime * (1.0 + _wire.slack)
	_wire.start_target = _hand_anchor
	_wire.end_target = self
	add_child(_wire)
	_wire.set_physics_process(false)
	_wire.visible = false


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
			queue_free()
			return
		# Recall is retrieval, with no new damage or steering during the catch.
		global_position += offset.normalized() * distance
	if _mesh != null:
		_mesh.rotate_y(_speed * delta)
	_hand_anchor.global_position = source.global_position + Vector3.UP * definition.projectile_height
	_wire.visible = _wire_held and state == State.FLIGHT
	if _wire.visible:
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
