class_name ToolRigDef
extends Resource
## T-095: how a ninja tool sits on the Ronin: its pieces, their carry spots, hand grips and wire.
## Pure attachment data; the gameplay side (moves, ammo) is T-082's NinjaToolDef.

## Matches PlayerController.ninja_tool (`kunai`, `shuriken`, `sword`, `giant_shuriken`).
@export var tool_id: StringName = &""
@export var pieces: Array[ToolPiece] = []
## The piece a wire ties to when thrown, if the tool has a wire (`&""` for none).
@export var wire_piece: StringName = &""
## T-097: the piece whose holder shows the ammo count (`&""` for none, e.g. the sword's spin
## charge).
@export var ammo_piece: StringName = &""


func piece(piece_id: StringName) -> ToolPiece:
	for p: ToolPiece in pieces:
		if p.piece_id == piece_id:
			return p
	return null
