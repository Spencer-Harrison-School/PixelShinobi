class_name RunPostureModifier
extends SkeletonModifier3D
## T-131: applies RunPosture's lean over whatever clip was sampled this frame. Runs ahead of the
## cloth and grip modifiers, so cloth swings off the leaned body.

var profile: RunPostureProfile
## World space (x, z): direction the head tips, length in radians.
var lean: Vector2 = Vector2.ZERO
## T-132: how far the body still trails the heading (radians about world up).
var turn_lag: float = 0.0
## T-132: the speed posture, same form as `lean`. Bent into the spine only.
var speed_lean: Vector2 = Vector2.ZERO
## World height of the floor under the character.
var ground_y: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or profile == null:
		return
	apply_turn(sk, turn_lag, profile)
	apply_lean(sk, lean, profile, ground_y)
	apply_lean(sk, speed_lean, profile, ground_y, 0.0)


## Tip the body by `world_lean`: part at the hips about the floor point under them, the rest bent
## into the spine and chest, and the head turned part of the way back. `hips_share` overrides the
## profile's (0 keeps the hips and legs exactly where the clip put them).
static func apply_lean(sk: Skeleton3D, world_lean: Vector2, cfg: RunPostureProfile, floor_y: float, hips_share: float = -1.0) -> void:
	var angle: float = world_lean.length()
	if angle < 0.00001:
		return
	var hips: int = sk.find_bone(cfg.hips_bone)
	if hips < 0:
		return
	var to_world: Transform3D = sk.global_transform
	var direction: Vector3 = Vector3(world_lean.x, 0.0, world_lean.y) / angle
	# Turning about (up x direction) tips an upright body toward `direction`.
	var axis: Vector3 = (to_world.basis.orthonormalized().inverse() * Vector3.UP.cross(direction)).normalized()

	if hips_share < 0.0:
		hips_share = cfg.hips_share
	hips_share = clampf(hips_share, 0.0, 1.0)
	# The spine keeps its proportion to the chest whatever the hips take.
	var upper: float = 1.0 - hips_share
	var profile_upper: float = maxf(1.0 - clampf(cfg.hips_share, 0.0, 1.0), 0.0001)
	var spine_share: float = upper * clampf(cfg.spine_share / profile_upper, 0.0, 1.0)
	var chest_share: float = upper - spine_share

	if hips_share > 0.0:
		var pose: Transform3D = sk.get_bone_global_pose(hips)
		var under: Vector3 = to_world * pose.origin
		under.y = floor_y
		var pivot: Vector3 = to_world.affine_inverse() * under
		var turn: Basis = Basis(axis, angle * hips_share)
		sk.set_bone_global_pose(hips, Transform3D(turn * pose.basis, pivot + turn * (pose.origin - pivot)))

	_turn_in_place(sk, sk.find_bone(cfg.spine_bone), axis, angle * spine_share)
	_turn_in_place(sk, sk.find_bone(cfg.chest_bone), axis, angle * chest_share)
	_turn_in_place(sk, sk.find_bone(cfg.head_bone), axis, -angle * clampf(cfg.head_level, 0.0, 1.0))


## T-132: hold the body `lag` radians behind the heading (about world up, through the hips), with
## the chest and then the head already part of the way round: eyes, shoulders, hips.
static func apply_turn(sk: Skeleton3D, lag: float, cfg: RunPostureProfile) -> void:
	if absf(lag) < 0.00001:
		return
	var hips: int = sk.find_bone(cfg.hips_bone)
	if hips < 0:
		return
	var up: Vector3 = (sk.global_transform.basis.orthonormalized().inverse() * Vector3.UP).normalized()
	_turn_in_place(sk, hips, up, lag)
	var limit: float = deg_to_rad(cfg.lead_twist_max_degrees)
	var chest_lead: float = clampf(cfg.chest_lead, 0.0, 1.0)
	var head_lead: float = clampf(cfg.head_lead, chest_lead, 1.0)
	var chest_twist: float = clampf(-lag * chest_lead, -limit, limit)
	var head_twist: float = clampf(-lag * head_lead - chest_twist, -limit, limit)
	_turn_in_place(sk, sk.find_bone(cfg.chest_bone), up, chest_twist)
	_turn_in_place(sk, sk.find_bone(cfg.head_bone), up, head_twist)


static func _turn_in_place(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if bone < 0 or is_zero_approx(angle):
		return
	var pose: Transform3D = sk.get_bone_global_pose(bone)
	sk.set_bone_global_pose(bone, Transform3D(Basis(axis, angle) * pose.basis, pose.origin))
