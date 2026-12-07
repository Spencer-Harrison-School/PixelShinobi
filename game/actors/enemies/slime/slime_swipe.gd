class_name SlimeSwipe
extends RefCounted
## Shared phase sampler for visible deformation, warning and swept damage.
static func sample(definition: EnemyDef, phase: EnemyAttackPose.Phase, progress: float) -> Dictionary:
	var p: float = clampf(progress, 0.0, 1.0)
	var angle: float = -definition.swipe_half_angle
	var extension: float = 0.0
	var height: float = 1.0
	match phase:
		EnemyAttackPose.Phase.WINDUP:
			extension = smoothstep(0.05, 0.85, p)
			height = lerpf(1.0, 0.78, smoothstep(0.0, 1.0, p))
		EnemyAttackPose.Phase.ACTIVE:
			angle = lerpf(-definition.swipe_half_angle, definition.swipe_half_angle, p)
			extension = 1.0
			height = lerpf(0.78, 0.92, p)
		EnemyAttackPose.Phase.RECOVERY:
			angle = definition.swipe_half_angle + sin(p * PI) * 0.15
			extension = 1.0 - smoothstep(0.1, 0.85, p)
			height = lerpf(0.92, 1.0, smoothstep(0.0, 1.0, p))
	return {"angle": angle, "extension": extension, "height": height}

static func connects(offset: Vector3, direction: Vector3, previous: float, current: float, definition: EnemyDef) -> bool:
	var forward: Vector3 = direction.normalized()
	var right: Vector3 = Vector3.UP.cross(forward)
	var point := Vector2(offset.dot(right), offset.dot(forward))
	var angle: float = atan2(point.x, point.y)
	var first: float = lerpf(-definition.swipe_half_angle, definition.swipe_half_angle, clampf(previous, 0.0, 1.0))
	var last: float = lerpf(-definition.swipe_half_angle, definition.swipe_half_angle, clampf(current, 0.0, 1.0))
	var nearest_angle: float = clampf(angle, first, last)
	var ray := Vector2(sin(nearest_angle), cos(nearest_angle))
	var radius: float = clampf(point.dot(ray), definition.swipe_inner_radius, definition.swipe_tip_radius)
	return point.distance_to(ray * radius) <= definition.swipe_arm_radius + definition.swipe_target_radius
