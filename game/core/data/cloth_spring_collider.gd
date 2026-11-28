class_name ClothSpringCollider
extends Resource
## A body capsule that ClothSprings chains can't pass through. It is attached to a bone and
## runs along the bone's +Y from `start` to `start + length`.

@export var bone: String
@export var radius: float = 0.1
## Distance along the bone's +Y where the capsule's axis starts, in metres.
@export var start: float = 0.0
## Length of the capsule's axis (not counting the rounded ends), in metres.
@export var length: float = 0.3
## Extra offset in bone space, for example to push a torso capsule back.
@export var offset: Vector3 = Vector3.ZERO
