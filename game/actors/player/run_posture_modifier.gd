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
## T-133: stride length as a multiple of the clip's (1 leaves the legs alone).
var stride: float = 1.0
## World height of the floor under the character.
var ground_y: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or profile == null:
		return
	apply_stride(sk, stride, profile)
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


## T-133: lengthen or shorten the stride. The fore-aft position of the ball of each foot (skeleton +Z, measured
## from the character's origin, which is where the clip's planted feet are fixed to the floor)
## is scaled by `scale`, and the leg is solved again to reach it: knee kept in its plane, foot
## kept at its angle. A longer stride sinks the hips so the leg can reach.
static func apply_stride(sk: Skeleton3D, scale: float, cfg: RunPostureProfile) -> void:
	if is_equal_approx(scale, 1.0) or cfg.leg_bones.size() % 4 != 0:
		return
	# Read every ankle target from the clean pose before the hips move.
	var targets: Array[Vector3] = []
	var foot_bases: Array[Basis] = []
	for leg: int in cfg.leg_bones.size() / 4:
		var foot: int = sk.find_bone(cfg.leg_bones[leg * 4 + 2])
		if foot < 0:
			return
		var pose: Transform3D = sk.get_bone_global_pose(foot)
		var toe: int = sk.find_bone(cfg.leg_bones[leg * 4 + 3])
		var ball_z: float = sk.get_bone_global_pose(toe).origin.z if toe >= 0 else pose.origin.z
		# The ball moves to scale x its place; the foot keeps its angle, so the ankle moves with it.
		targets.append(pose.origin + Vector3(0.0, 0.0, (scale - 1.0) * ball_z))
		foot_bases.append(pose.basis)
	var hips: int = sk.find_bone(cfg.hips_bone)
	if scale > 1.0 and hips >= 0 and cfg.stride_hips_drop > 0.0:
		var hips_pose: Transform3D = sk.get_bone_global_pose(hips)
		hips_pose.origin.y -= cfg.stride_hips_drop * (scale - 1.0)
		sk.set_bone_global_pose(hips, hips_pose)
	for leg: int in cfg.leg_bones.size() / 4:
		_solve_leg(sk, sk.find_bone(cfg.leg_bones[leg * 4]), sk.find_bone(cfg.leg_bones[leg * 4 + 1]),
			sk.find_bone(cfg.leg_bones[leg * 4 + 2]), targets[leg], foot_bases[leg], cfg.leg_max_reach)


## Two-bone IK in skeleton space: put the `foot` bone's origin on `target`.
static func _solve_leg(sk: Skeleton3D, thigh: int, shin: int, foot: int, target: Vector3, foot_basis: Basis, max_reach: float) -> void:
	if thigh < 0 or shin < 0 or foot < 0:
		return
	var hip: Vector3 = sk.get_bone_global_pose(thigh).origin
	var knee: Vector3 = sk.get_bone_global_pose(shin).origin
	var ankle: Vector3 = sk.get_bone_global_pose(foot).origin
	var upper: float = hip.distance_to(knee)
	var lower: float = knee.distance_to(ankle)
	var reach: Vector3 = target - hip
	var distance: float = clampf(reach.length(), absf(upper - lower) + 0.001, (upper + lower) * max_reach)
	if upper < 0.0001 or lower < 0.0001 or reach.length() < 0.0001:
		return
	var along: Vector3 = reach.normalized()
	# The knee keeps the side of the leg it bent toward in the clip, not of the new leg line: a
	# nearly straight leg would otherwise flip when the line swings past the knee.
	var old_along: Vector3 = (ankle - hip).normalized()
	var bend: Vector3 = (knee - hip) - old_along * (knee - hip).dot(old_along)
	if bend.length() < 0.005:
		bend = Vector3(0.0, 0.0, 1.0) # knees bend forward
	bend -= along * bend.dot(along)
	if bend.length() < 0.0001:
		bend = Vector3(0.0, 0.0, 1.0) - along * along.z
	bend = bend.normalized()
	var to_knee: float = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var out: float = sqrt(maxf(upper * upper - to_knee * to_knee, 0.0))
	var new_knee: Vector3 = hip + along * to_knee + bend * out
	var new_ankle: Vector3 = hip + along * distance
	_aim(sk, thigh, knee - hip, new_knee - hip)
	var moved_ankle: Vector3 = sk.get_bone_global_pose(foot).origin
	_aim(sk, shin, moved_ankle - new_knee, new_ankle - new_knee)
	var foot_pose: Transform3D = sk.get_bone_global_pose(foot)
	sk.set_bone_global_pose(foot, Transform3D(foot_basis, foot_pose.origin))


## Turn `bone` in place by the shortest arc that takes direction `from` to `to`.
static func _aim(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var arc: Quaternion = Quaternion(from.normalized(), to.normalized())
	var pose: Transform3D = sk.get_bone_global_pose(bone)
	sk.set_bone_global_pose(bone, Transform3D(Basis(arc) * pose.basis, pose.origin))
