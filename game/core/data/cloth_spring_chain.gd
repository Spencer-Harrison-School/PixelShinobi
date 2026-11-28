class_name ClothSpringChain
extends Resource
## One spring-bone chain (a scarf tail or a poncho panel) for ClothSprings. It becomes one
## setting of a SpringBoneSimulator3D. The animated pose is the rest target: the spring only
## adds lag, overshoot and settle on top of the authored clip.

@export var id: StringName
## First simulated bone. Its parent stays animated, so the chain stays attached.
@export var root_bone: String
## Last bone of the chain. Same as root_bone for a single-bone panel.
@export var end_bone: String
## Length of the virtual tip past end_bone's head, along its +Y (the bone's direction). A
## leaf bone has no child to aim at, so without a tip it can't swing.
@export var tip_length: float = 0.25

@export_group("Spring")
## How strongly each joint returns to the animated pose. Higher is stiffer cloth.
@export_range(0.0, 8.0, 0.01) var stiffness: float = 1.0
## Damping. Higher settles sooner with less overshoot.
@export_range(0.0, 1.0, 0.01) var drag: float = 0.4
## Extra pull in gravity_direction, on top of the animated pose. Keep it small: the clips
## already author the hang.
@export_range(0.0, 4.0, 0.01) var gravity: float = 0.0
@export var gravity_direction: Vector3 = Vector3.DOWN
## Collision radius of each joint, in metres.
@export_range(0.0, 0.3, 0.005) var radius: float = 0.03
