class_name ToolPiece
extends Resource
## T-095: one physical object of a ninja tool (the jian, the ninjato, a kunai, a shuriken, the
## giant shuriken), where it is carried and how it is held.

@export var piece_id: StringName = &""
## The tool model (game/actors/tools/model/*.glb).
@export var model: PackedScene
## The first grip is the default.
@export var grips: Array[ToolGrip] = []
## T-096: move ids (NinjaToolDef link and B moves) that bring this piece into the hand.
@export var moves: Array[StringName] = []

@export_group("Thrown")
## T-099: when thrown, fly point-first (blade +Y along the flight: kunai) or flat as it lies
## (shuriken). 
@export var flight_point_forward: bool = true
## Spin about the model's own +Y while in flight, radians per second (a flat star spins).
@export var flight_spin: float = 0.0

@export_group("Carry")
## Bone the carry spot rides on (`Chest`, `Hips`, `Thigh_R`, ...).
@export var carry_bone: StringName = &"Chest"
## The holder (or the carried tool itself, when there is no holder) in the carry bone's space.
@export var carry_offset: Transform3D = Transform3D.IDENTITY
## Scabbard, holster or pouch, with `Tool` sockets (`Tool0`, `Tool1`, ... when it holds several).
@export var holder: PackedScene
## Socket name in the holder; with `carried_count` > 1 the sockets are this name plus 0, 1, ...
@export var holder_socket: StringName = &"Tool"
## Copies shown in the holder when full (kunai 3, shuriken 2). The ammo count can lower it.
@export_range(0, 8, 1) var carried_count: int = 1
## Optional different model while carried (the giant shuriken folds up on the back).
@export var carry_model: PackedScene
## Leave the carried copy in place while the tool is drawn (the stock of throwing items) instead
## of taking it out of the holder.
@export var keep_carried_when_drawn: bool = false


func grip(grip_name: StringName = &"") -> ToolGrip:
	if grips.is_empty():
		return null
	if grip_name != &"":
		for g: ToolGrip in grips:
			if g.grip_name == grip_name:
				return g
	return grips[0]


func socket_name(copy_index: int) -> StringName:
	return holder_socket if carried_count <= 1 else StringName("%s%d" % [holder_socket, copy_index])
