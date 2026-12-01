class_name ToolMount
extends Node
## T-095: puts the run's ninja tool on the Ronin: carried in its scabbard, holster or pouch, and
## moved into a hand and back by `draw` / `stow` (callable from animation method tracks).
##
## Everything about where a tool sits is data (ToolRigDef, ToolPiece, ToolGrip, GripPose in
## `game/actors/tools/rig/`). The mount builds BoneAttachment3D nodes on the model's skeleton for
## the hands and carry bones, and a GripPoseModifier that closes the hand on a drawn tool over
## every clip.
##
## Ammo: `set_stock` sets how many of a piece the player has (the drawn one included); the holder
## shows as many as fit. `detach` hands the drawn model over to a projectile.

signal tool_equipped(tool_id: StringName)
signal tool_drawn(piece_id: StringName)
signal tool_stowed(piece_id: StringName)

const HAND_BONES: Array[StringName] = [&"Hand_L", &"Hand_R"]

@export var model_root: Node3D
@export var library: ToolRigLibrary = preload("res://actors/tools/rig/tool_rigs.tres")
## Tool equipped on bind (`&""` for none). Follows the controller's `tool_changed` if set.
@export var tool_id: StringName = &""
## Optional node with a `tool_changed(tool_id)` signal and a `ninja_tool` property
## (PlayerController). The mount then always shows the run's tool.
@export var controller: Node
## The palm centre in each hand bone's space: where the wire leaves the hand and what grips are
## measured from (x across the knuckles, y toward the fingers, z out of the palm).
@export var palm_offset_r: Vector3 = Vector3(0.0, 0.08, 0.032)
@export var palm_offset_l: Vector3 = Vector3(0.0, 0.08, 0.032)
@export var style_profile: VisualStyleProfile
## T-096: seconds a drawn tool stays in hand after its move, before it goes back (sheathing
## animation is out of scope; it snaps back).
@export var stow_delay: float = 0.6

var rig: ToolRigDef
var _skeleton: Skeleton3D
var _grip_modifier: GripPoseModifier
var _hands: Dictionary = {}       # hand bone -> BoneAttachment3D
var _palms: Dictionary = {}       # hand bone -> Node3D
var _carry_bones: Dictionary = {} # bone -> BoneAttachment3D
var _states: Dictionary = {}      # piece_id -> PieceState
var _stow_timer: float = INF      # counting down to stow_all once released


class PieceState:
	var piece: ToolPiece
	var holder: Node3D            # holder model, or a plain node when the piece has none
	var carried: Array[Node3D] = []
	var hand_tool: Node3D
	var grip: ToolGrip
	var stock: int = -1           # -1: full


func _ready() -> void:
	if controller != null:
		if controller.has_signal(&"tool_changed"):
			controller.connect(&"tool_changed", _on_tool_changed)
		# T-097: the holder shows what the player has left.
		if controller.has_signal(&"tool_ammo_changed"):
			controller.connect(&"tool_ammo_changed", _on_ammo_changed)
		var current: Variant = controller.get(&"ninja_tool")
		if current != null and String(current) != "":
			tool_id = StringName(String(current))
	if model_root != null:
		bind_model(model_root)


func bind_model(root: Node3D) -> void:
	_clear_all()
	model_root = root
	_skeleton = _find_skeleton(root) if root != null else null
	if _skeleton == null:
		return
	_grip_modifier = GripPoseModifier.new()
	_grip_modifier.name = "GripPoseModifier"
	_skeleton.add_child(_grip_modifier)
	for bone: StringName in HAND_BONES:
		var hand: BoneAttachment3D = _attachment(bone, "ToolHand_%s" % bone)
		_hands[bone] = hand
		var palm := Node3D.new()
		palm.name = "Palm"
		palm.position = palm_offset_l if bone == &"Hand_L" else palm_offset_r
		hand.add_child(palm)
		_palms[bone] = palm
	if tool_id != &"":
		equip(tool_id)


## Show `id`'s tool carried on the body (and nothing else). `&""` removes every tool.
func equip(id: StringName) -> bool:
	_clear_tool()
	tool_id = id
	if id == &"" or library == null:
		return false
	rig = library.find(id)
	if rig == null:
		push_warning("ToolMount: no rig for tool '%s'" % id)
		return false
	if _skeleton == null:
		return false
	for piece: ToolPiece in rig.pieces:
		_build_carry(piece)
	var ammo: Variant = controller.get(&"tool_ammo") if controller != null else null
	if ammo is ToolAmmo:
		_on_ammo_changed((ammo as ToolAmmo).available(), 0)
	tool_equipped.emit(id)
	return true


func equipped() -> StringName:
	return rig.tool_id if rig != null else &""


func piece_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if rig != null:
		for p: ToolPiece in rig.pieces:
			out.append(p.piece_id)
	return out


## Take `piece_id` out of its carry spot into its grip's hand. Returns the model in the hand.
func draw(piece_id: StringName, grip_name: StringName = &"") -> Node3D:
	var st: PieceState = _states.get(piece_id) as PieceState
	if st == null:
		return null
	var grip: ToolGrip = st.piece.grip(grip_name)
	if grip == null:
		return null
	if st.hand_tool == null:
		st.hand_tool = _instance(st.piece.model)
		st.hand_tool.name = String(piece_id)
	var hand: BoneAttachment3D = _hand(grip.hand_bone)
	if st.hand_tool.get_parent() == null:
		hand.add_child(st.hand_tool)
	elif st.hand_tool.get_parent() != hand:
		st.hand_tool.reparent(hand, false)
	# Regripping in the other hand opens the old one.
	if st.grip != null and st.grip.side() != grip.side():
		var old_side: StringName = st.grip.side()
		st.grip = grip
		_release_hand(old_side)
	st.grip = grip
	st.hand_tool.transform = grip.offset
	_grip_modifier.set_grip(grip.side(), grip.pose)
	_refresh_carried(st)
	tool_drawn.emit(piece_id)
	return st.hand_tool


## Put `piece_id` back in its carry spot and open the hand.
func stow(piece_id: StringName) -> void:
	var st: PieceState = _states.get(piece_id) as PieceState
	if st == null or st.hand_tool == null:
		return
	var side: StringName = st.grip.side()
	st.hand_tool.queue_free()
	st.hand_tool = null
	st.grip = null
	_release_hand(side)
	_refresh_carried(st)
	tool_stowed.emit(piece_id)


func draw_all() -> void:
	for id: StringName in piece_ids():
		draw(id)


func stow_all() -> void:
	for id: StringName in piece_ids():
		stow(id)


## Switch a drawn piece to another grip (kunai forward / reverse) without stowing it.
func set_grip(piece_id: StringName, grip_name: StringName) -> void:
	if is_drawn(piece_id):
		draw(piece_id, grip_name)


func is_drawn(piece_id: StringName) -> bool:
	var st: PieceState = _states.get(piece_id) as PieceState
	return st != null and st.hand_tool != null


func current_grip(piece_id: StringName) -> ToolGrip:
	var st: PieceState = _states.get(piece_id) as PieceState
	return st.grip if st != null else null


## The model in the hand if drawn, else the first carried copy.
func tool_node(piece_id: StringName) -> Node3D:
	var st: PieceState = _states.get(piece_id) as PieceState
	if st == null:
		return null
	if st.hand_tool != null:
		return st.hand_tool
	for c: Node3D in st.carried:
		if c.visible:
			return c
	return null


## A named socket (`Grip`, `Tip`, `Wire`, `Pommel`) on the piece's current model.
func socket(piece_id: StringName, socket_name: StringName) -> Node3D:
	var node: Node3D = tool_node(piece_id)
	return node.find_child(String(socket_name), true, false) as Node3D if node != null else null


## The palm anchor of a hand bone (`Hand_R` / `Hand_L`): where a wire leaves the hand.
func palm(hand_bone: StringName = &"Hand_R") -> Node3D:
	return _palms.get(hand_bone) as Node3D


func grip_modifier() -> GripPoseModifier:
	return _grip_modifier


## Hook `wire` from the throwing hand to the piece's `Wire` socket. Call after `detach` too: the
## socket travels with the thrown model.
func hook_wire(wire: WireRope, piece_id: StringName = &"") -> void:
	var id: StringName = piece_id if piece_id != &"" else (rig.wire_piece if rig != null else &"")
	var st: PieceState = _states.get(id) as PieceState
	if wire == null or st == null:
		return
	var hand_bone: StringName = st.grip.hand_bone if st.grip != null else st.piece.grip().hand_bone
	wire.start_target = palm(hand_bone)
	wire.end_target = socket(id, &"Wire")


## How many of a piece the player holds, the drawn one included (-1: full). The holder shows as
## many as fit.
func set_stock(piece_id: StringName, count: int) -> void:
	var st: PieceState = _states.get(piece_id) as PieceState
	if st == null:
		return
	st.stock = count
	_refresh_carried(st)


## How many carried copies of a piece show in its holder right now.
func carried_visible(piece_id: StringName) -> int:
	var st: PieceState = _states.get(piece_id) as PieceState
	if st == null:
		return 0
	var n: int = 0
	for c: Node3D in st.carried:
		if c.visible:
			n += 1
	return n


## Let go of the drawn model for a throw: it is moved under `new_parent` (default: the current
## scene) keeping its world transform, and the hand opens. The mount no longer owns it.
func detach(piece_id: StringName, new_parent: Node = null) -> Node3D:
	var st: PieceState = _states.get(piece_id) as PieceState
	if st == null or st.hand_tool == null:
		return null
	var node: Node3D = st.hand_tool
	var parent: Node = new_parent if new_parent != null else get_tree().current_scene
	node.reparent(parent, true)
	var side: StringName = st.grip.side()
	st.hand_tool = null
	st.grip = null
	_release_hand(side)
	_refresh_carried(st)
	return node


## T-096: a move started. Draws every piece whose `moves` lists it and holds them in hand until
## `release`. Returns whether the move uses the tool.
func use_for_move(move_id: StringName) -> bool:
	if rig == null:
		return false
	var used: bool = false
	for p: ToolPiece in rig.pieces:
		if p.moves.has(move_id):
			used = true
			if not is_drawn(p.piece_id):
				draw(p.piece_id)
	if used:
		_stow_timer = INF
	return used


## T-096: the tool moves are over; stow after `delay` (default `stow_delay`). Repeated calls
## don't restart a countdown already running.
func release(delay: float = -1.0) -> void:
	if _stow_timer == INF and _any_drawn():
		_stow_timer = stow_delay if delay < 0.0 else delay


func _process(delta: float) -> void:
	if _stow_timer == INF:
		return
	_stow_timer -= delta
	if _stow_timer <= 0.0:
		_stow_timer = INF
		stow_all()


func _any_drawn() -> bool:
	for st: PieceState in _states.values():
		if st.hand_tool != null:
			return true
	return false


# ------------------------------------------------------------------------------- internals


func _on_ammo_changed(available: int, _capacity: int) -> void:
	if rig != null and rig.ammo_piece != &"":
		# `available` still counts a drawn, unthrown item; set_stock counts the drawn one too.
		set_stock(rig.ammo_piece, available)


func _on_tool_changed(id: StringName) -> void:
	if _skeleton != null:
		equip(id)
	else:
		tool_id = id


func _build_carry(piece: ToolPiece) -> void:
	var st := PieceState.new()
	st.piece = piece
	var bone_node: BoneAttachment3D = _carry_bone(piece.carry_bone)
	if bone_node == null:
		push_warning("ToolMount: no carry bone '%s'" % piece.carry_bone)
		return
	var carried_scene: PackedScene = piece.carry_model if piece.carry_model != null else piece.model
	if piece.holder != null:
		st.holder = _instance(piece.holder)
	else:
		st.holder = Node3D.new()
	st.holder.name = "%sCarry" % piece.piece_id
	st.holder.transform = piece.carry_offset
	bone_node.add_child(st.holder)
	for i: int in maxi(piece.carried_count, 1 if piece.holder == null else 0):
		var copy: Node3D = _instance(carried_scene)
		var sock: Node3D = st.holder.find_child(String(piece.socket_name(i)), true, false) as Node3D if piece.holder != null else null
		if piece.holder != null and sock == null:
			push_warning("ToolMount: holder for '%s' has no socket %s" % [piece.piece_id, piece.socket_name(i)])
		(sock if sock != null else st.holder).add_child(copy)
		st.carried.append(copy)
	_states[piece.piece_id] = st
	_refresh_carried(st)


func _refresh_carried(st: PieceState) -> void:
	var drawn: int = 1 if st.hand_tool != null else 0
	var full: int = st.carried.size()
	var available: int = maxi((full if st.stock < 0 else st.stock) - drawn, 0)
	for i: int in full:
		st.carried[i].visible = i < available


func _release_hand(side: StringName) -> void:
	# Another drawn piece may still use this hand (never today, but keep it right).
	for st: PieceState in _states.values():
		if st.hand_tool != null and st.grip != null and st.grip.side() == side:
			_grip_modifier.set_grip(side, st.grip.pose)
			return
	_grip_modifier.set_grip(side, null)


func _hand(bone: StringName) -> BoneAttachment3D:
	if not _hands.has(bone):
		_hands[bone] = _attachment(bone, "ToolHand_%s" % bone)
	return _hands[bone] as BoneAttachment3D


func _carry_bone(bone: StringName) -> BoneAttachment3D:
	if not _carry_bones.has(bone):
		if _skeleton.find_bone(bone) < 0:
			return null
		_carry_bones[bone] = _attachment(bone, "ToolCarry_%s" % bone)
	return _carry_bones[bone] as BoneAttachment3D


func _attachment(bone: StringName, node_name: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.name = node_name
	a.bone_name = bone
	_skeleton.add_child(a)
	return a


func _instance(scene: PackedScene) -> Node3D:
	var node: Node3D = scene.instantiate() as Node3D
	ToolModelStyler.stylize(node, style_profile)
	return node


func _clear_tool() -> void:
	for st: PieceState in _states.values():
		if st.hand_tool != null and is_instance_valid(st.hand_tool):
			st.hand_tool.queue_free()
		if st.holder != null and is_instance_valid(st.holder):
			st.holder.queue_free()
	_states.clear()
	rig = null
	if _grip_modifier != null:
		_grip_modifier.set_grip(&"L", null, true)
		_grip_modifier.set_grip(&"R", null, true)


func _clear_all() -> void:
	_clear_tool()
	var nodes: Array = [_grip_modifier]
	nodes.append_array(_hands.values())
	nodes.append_array(_carry_bones.values())
	for n: Variant in nodes:
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_grip_modifier = null
	_hands.clear()
	_palms.clear()
	_carry_bones.clear()
	_skeleton = null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null
