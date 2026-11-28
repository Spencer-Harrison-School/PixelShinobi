class_name ClothSpringProfile
extends Resource
## Spring-bone follow-through for a character's cloth: which chains swing, how stiff they are,
## and which body capsules they collide with. Built into a SpringBoneSimulator3D by
## ClothSprings.

@export var chains: Array[ClothSpringChain] = []
@export var colliders: Array[ClothSpringCollider] = []
## Stiff panels (the poncho) on a clamped hinge, so they never swing into the body.
@export var panels: Array[ClothPanelSpring] = []
## If the skeleton moves further than this in one physics frame (a teleport or respawn), the
## springs restart from the current pose instead of whipping across the gap. Metres.
@export var teleport_reset_distance: float = 2.0


func chain(chain_id: StringName) -> ClothSpringChain:
	for c: ClothSpringChain in chains:
		if c != null and c.id == chain_id:
			return c
	return null
