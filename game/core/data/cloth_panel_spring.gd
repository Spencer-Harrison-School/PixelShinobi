class_name ClothPanelSpring
extends Resource
## A stiff cloth panel (a poncho front or back) that swings on one hinge, across the body's
## side axis. Unlike a free spring chain it is clamped: it can swing outward, away from the
## body, but only a little inward, so it never passes through the torso or legs. Used by
## ClothPanelModifier.

@export var id: StringName
@export var bone: String
## Distance from the bone's head to the panel's hem, along the bone's +Y. Metres.
@export var length: float = 0.54
## Which way is "away from the body", in skeleton space (front panel +Z, back panel -Z).
@export var outward: Vector3 = Vector3(0, 0, 1)

@export_group("Spring")
## Pull of the hem toward its animated position (1/s²). Higher is a stiffer panel.
@export var stiffness: float = 160.0
## Damping of the hem's motion relative to the body (1/s). Higher stops overshoot sooner.
@export var damping: float = 6.0
## Damping of the hem's motion relative to the world: the air. It makes the panel trail
## when the body moves (1/s). The trail at speed v is about air_drag × v / stiffness metres.
@export var air_drag: float = 1.5

@export_group("Limits")
## Furthest the panel may swing away from the body past its animated angle, degrees.
@export_range(0.0, 90.0, 0.5) var max_outward_degrees: float = 40.0
## Furthest the panel may swing toward the body past its animated angle, degrees. Keep it
## near 0: the animated pose already sits against the body.
@export_range(0.0, 30.0, 0.5) var max_inward_degrees: float = 2.0
