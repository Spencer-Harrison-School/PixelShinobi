class_name ClothSpringProfile
extends Resource
## A character's soft cloth (T-069): which chains swing, how, and which body capsules they
## can't pass through. Built into a ClothChainModifier by ClothSprings.

@export var chains: Array[ClothSpringChain] = []
@export var colliders: Array[ClothSpringCollider] = []
## Linked neighbours (same link_group) may pull apart to this many times their animated
## distance before the link holds them. Above 1 lets the drape open a little.
@export_range(1.0, 3.0, 0.01) var link_max_stretch: float = 1.25
## Neighbours further apart than this round the body, in degrees, are not linked (the open front
## of a coat).
@export_range(0.0, 180.0, 1.0) var link_max_gap_degrees: float = 70.0
## If the skeleton moves further than this in one physics frame (a teleport or respawn), the
## cloth restarts from the current pose instead of whipping across the gap. Metres.
@export var teleport_reset_distance: float = 2.0


func chain(chain_id: StringName) -> ClothSpringChain:
	for c: ClothSpringChain in chains:
		if c != null and c.id == chain_id:
			return c
	return null
