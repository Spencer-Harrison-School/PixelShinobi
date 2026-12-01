class_name GripPoseModifier
extends SkeletonModifier3D
## T-095: holds a tool's grip pose on one or both hands, over every clip.
##
## Clips bake their own finger poses (fists for kicks, open hands for the run, seals for weaves).
## While a tool is drawn, this replaces the finger rotations of that hand with the tool's
## GripPose, blended in and out over `blend_time`. Only finger bones are touched; the wrist, arm
## and everything else still come from the clip.

const FINGERS: Array[StringName] = [&"Thumb", &"Index", &"Middle", &"Ring", &"Pinky"]
const SIDES: Array[StringName] = [&"L", &"R"]

## Seconds to close or open the hand.
@export var blend_time: float = 0.08

var _poses: Dictionary = {}    # side -> GripPose
var _weights: Dictionary = {&"L": 0.0, &"R": 0.0}
var _targets: Dictionary = {&"L": 0.0, &"R": 0.0}
var _bones: Dictionary = {}    # side -> Array[Vector3i]  (bone index, finger index, joint)
var _bound_skeleton: Skeleton3D


## Close `side`'s hand (`&"L"` / `&"R"`) on `pose`; null opens it again.
func set_grip(side: StringName, pose: GripPose, instant: bool = false) -> void:
	if pose != null:
		_poses[side] = pose
	_targets[side] = 1.0 if pose != null else 0.0
	if instant:
		_weights[side] = _targets[side]


func grip(side: StringName) -> GripPose:
	return _poses.get(side) as GripPose if _targets.get(side, 0.0) > 0.0 else null


func weight(side: StringName) -> float:
	return float(_weights.get(side, 0.0))


func _process_modification_with_delta(delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	if sk != _bound_skeleton:
		_bind(sk)
	var rate: float = 1.0 / maxf(blend_time, 0.001)
	for side: StringName in SIDES:
		var w: float = move_toward(float(_weights[side]), float(_targets[side]), rate * delta)
		_weights[side] = w
		var pose: GripPose = _poses.get(side) as GripPose
		if w <= 0.0 or pose == null:
			continue
		var eased: float = smoothstep(0.0, 1.0, w)
		for entry: Vector3i in _bones[side]:
			var rest: Quaternion = sk.get_bone_rest(entry.x).basis.get_rotation_quaternion()
			var target: Quaternion = rest * pose.joint_rotation(FINGERS[entry.y], entry.z)
			var current: Quaternion = sk.get_bone_pose_rotation(entry.x)
			sk.set_bone_pose_rotation(entry.x, current.slerp(target, eased) if eased < 1.0 else target)


func _bind(sk: Skeleton3D) -> void:
	_bound_skeleton = sk
	for side: StringName in SIDES:
		var list: Array[Vector3i] = []
		for f: int in FINGERS.size():
			for j: int in range(1, 4):
				var idx: int = sk.find_bone("%s%d_%s" % [FINGERS[f], j, side])
				if idx >= 0:
					list.append(Vector3i(idx, f, j))
		_bones[side] = list
