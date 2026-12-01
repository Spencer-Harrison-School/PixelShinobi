class_name GripPose
extends Resource
## T-095: a closed-hand finger pose for holding a tool (sword grip, kunai grip, shuriken pinch,
## giant shuriken hub grip). GripPoseModifier lays it over whatever clip is playing.
##
## Each finger is three joint angles in degrees (knuckle, middle, tip) about the bone's local +X,
## which curls the finger into the palm (art/characters/ronin_shinobi/rig.py). The thumb also
## swings across the palm about its local Z before it curls.

@export var thumb: Vector3 = Vector3(20.0, 20.0, 20.0)
@export var index: Vector3 = Vector3(60.0, 60.0, 40.0)
@export var middle: Vector3 = Vector3(65.0, 65.0, 45.0)
@export var ring: Vector3 = Vector3(70.0, 70.0, 45.0)
@export var pinky: Vector3 = Vector3(75.0, 70.0, 45.0)
## Thumb1 swing about its local Z (degrees, positive across the palm), applied before the curl.
@export var thumb_swing: float = 0.0
## Thumb1 twist about its own length (local Y, degrees): turns the pad to face the fingers.
@export var thumb_twist: float = 0.0


## Degrees for joint 1..3 of a finger (`&"Thumb"`, `&"Index"`, ...).
func finger(finger_name: StringName) -> Vector3:
	match finger_name:
		&"Thumb":
			return thumb
		&"Index":
			return index
		&"Middle":
			return middle
		&"Ring":
			return ring
		&"Pinky":
			return pinky
	return Vector3.ZERO


## The local rotation (relative to the bone's rest) for one finger joint, `joint` 1..3.
func joint_rotation(finger_name: StringName, joint: int) -> Quaternion:
	var deg: float = finger(finger_name)[clampi(joint - 1, 0, 2)]
	var curl := Quaternion(Vector3.RIGHT, deg_to_rad(deg))
	if finger_name == &"Thumb" and joint == 1:
		var swing := Quaternion(Vector3.BACK, deg_to_rad(thumb_swing))
		var twist := Quaternion(Vector3.UP, deg_to_rad(thumb_twist))
		return swing * twist * curl
	return curl
