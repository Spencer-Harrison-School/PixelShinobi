class_name ToolGrip
extends Resource
## T-095: one way to hold a tool: which hand, where the tool sits in it, and the finger pose.
## A kunai has a forward and a reverse grip; most tools have one.

@export var grip_name: StringName = &"default"
## The hand bone (`Hand_R` / `Hand_L`).
@export var hand_bone: StringName = &"Hand_R"
## The tool's origin in the hand bone's space. Hand bones: origin at the wrist, +Y toward the
## knuckles, +Z the palm's inward normal, X across the knuckles. Tool origins are the top of the
## handle (blade along +Y) or the centre (shuriken, flat in XZ).
@export var offset: Transform3D = Transform3D.IDENTITY
@export var pose: GripPose


func side() -> StringName:
	return &"L" if String(hand_bone).ends_with("_L") else &"R"
