class_name GroundMovement
extends RefCounted
## Shared acceleration and collision-safe low steps. All probes use the actor's real shape,
## mask and transform. A world floor, head clearance and a clear raised path are required.
const WORLD_LAYER: int = 1


static func accelerate(current: Vector3, desired: Vector3, acceleration: float, delta: float) -> Vector3:
	var flat: Vector2 = Vector2(current.x, current.z).move_toward(Vector2(desired.x, desired.z), acceleration * delta)
	return Vector3(flat.x, current.y, flat.y)


static func slide(body: CharacterBody3D, profile: CharacterMovementProfile, allow_step: bool = true) -> void:
	body.floor_snap_length = profile.floor_snap_distance
	if allow_step and body.velocity.y <= 0.0:
		_try_step_up(body, profile)
	body.move_and_slide()
	if body.velocity.y <= 0.0:
		body.apply_floor_snap()


static func _world_floor(collision: KinematicCollision3D, body: CharacterBody3D) -> bool:
	var collider: CollisionObject3D = collision.get_collider() as CollisionObject3D
	return collider != null and (collider.collision_layer & WORLD_LAYER) != 0 and collision.get_normal().dot(Vector3.UP) >= cos(body.floor_max_angle)


static func _try_step_up(body: CharacterBody3D, profile: CharacterMovementProfile) -> bool:
	var motion: Vector3 = Vector3(body.velocity.x, 0.0, body.velocity.z) * body.get_physics_process_delta_time()
	if motion.is_zero_approx() or profile.max_step_height <= 0.0:
		return false
	var from: Transform3D = body.global_transform
	var ground := KinematicCollision3D.new()
	if not body.is_on_floor():
		if not body.test_move(from, Vector3.DOWN * profile.floor_snap_distance, ground, profile.test_margin) or not _world_floor(ground, body):
			return false
	var obstruction := KinematicCollision3D.new()
	if not body.test_move(from, motion, obstruction, profile.test_margin):
		return false
	var obstacle: CollisionObject3D = obstruction.get_collider() as CollisionObject3D
	if obstacle == null or (obstacle.collision_layer & WORLD_LAYER) == 0:
		return false # Actors are never stairs.
	var lift: Vector3 = Vector3.UP * profile.max_step_height
	if body.test_move(from, lift, null, profile.test_margin):
		return false
	var raised: Transform3D = from
	raised.origin += lift
	var probe_motion: Vector3 = motion.normalized() * maxf(motion.length(), profile.step_forward_probe)
	if body.test_move(raised, probe_motion, null, profile.test_margin):
		return false
	raised.origin += probe_motion
	var landing := KinematicCollision3D.new()
	if not body.test_move(raised, Vector3.DOWN * (profile.max_step_height + profile.floor_snap_distance), landing, profile.test_margin):
		return false
	if not _world_floor(landing, body):
		return false
	var rise: float = (raised.origin + landing.get_travel()).y - from.origin.y
	if rise < profile.minimum_step_height or rise > profile.max_step_height + profile.test_margin:
		return false
	# Only raise here. move_and_slide still owns horizontal collision and floor contact.
	body.global_position.y += rise
	return true
