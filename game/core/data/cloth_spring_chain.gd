class_name ClothSpringChain
extends Resource
## One hanging piece of cloth, a coat panel or a scarf pennon, simulated by ClothChainModifier
## (T-069). Every bone from root_bone to end_bone swings, plus a virtual tip past the end bone
## (the hem). The animated clip is the pose the cloth is pulled toward. On top of it the cloth
## carries its own momentum in the world: it trails when the body runs, swings out on a turn and
## settles when the body stops.

@export var id: StringName
## First simulated bone. Its parent stays animated, so the chain stays attached.
@export var root_bone: String
## Last bone of the chain.
@export var end_bone: String
## Length of the virtual tip past end_bone's head, along its +Y: the distance to the hem. 0 uses
## the length of the segment before it (evenly split chains).
@export var tip_length: float = 0.0
## Chains with the same group are linked to their neighbours round the body, so a skirt moves
## as one drape instead of separate flaps. Empty: no links (a scarf pennon).
@export var link_group: StringName

@export_group("Motion")
## Pull toward the animated pose (1/s²). Low is soft and floaty, high follows the clip closely.
@export_range(0.0, 400.0, 0.5) var stiffness: float = 20.0
## Damping of motion relative to the animated pose (1/s). Higher overshoots less.
@export_range(0.0, 40.0, 0.1) var damping: float = 2.5
## Damping relative to the world: the air (1/s). This is what makes cloth trail and stream back
## when the body moves. At a steady speed v the hem lags about air_drag × v / stiffness metres,
## up to max_angle_degrees.
@export_range(0.0, 40.0, 0.1) var air_drag: float = 2.0
## Extra downward pull (m/s²). The clips already author the hang, so keep it small: the cloth
## settles this much lower than the clip (about gravity / stiffness metres at the hem).
@export_range(0.0, 20.0, 0.1) var gravity: float = 0.0
## Furthest each segment may turn away from its animated direction, in degrees.
@export_range(0.0, 180.0, 0.5) var max_angle_degrees: float = 70.0

@export_group("Collision")
## Whether the chain is pushed out of the profile's body capsules.
@export var collide: bool = true
## Collision radius of each joint and the tip, in metres.
@export_range(0.0, 0.3, 0.005) var radius: float = 0.03
