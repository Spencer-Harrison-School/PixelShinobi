extends GutTest
## T-095: ninja tools on the Ronin: carry spots, draw / stow, grips, ammo stock and the wire.

const MODEL: PackedScene = preload("res://actors/player/model/shinobi_mage.glb")
const LIBRARY: ToolRigLibrary = preload("res://actors/tools/rig/tool_rigs.tres")
const TOOL_IDS: Array[StringName] = [&"kunai", &"shuriken", &"sword", &"giant_shuriken"]

var model: Node3D
var skeleton: Skeleton3D
var mount: ToolMount


class FakeController:
	extends Node
	signal tool_changed(tool_id: StringName)
	var ninja_tool: String = "shuriken"


func before_each() -> void:
	model = MODEL.instantiate() as Node3D
	add_child_autofree(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	mount = ToolMount.new()
	add_child_autofree(mount)
	mount.bind_model(model)


func _hand(bone: StringName) -> Node:
	return skeleton.get_node("ToolHand_%s" % bone)


func test_library_covers_every_tool_with_valid_data() -> void:
	for id: StringName in TOOL_IDS:
		var r: ToolRigDef = LIBRARY.find(id)
		assert_not_null(r, String(id))
		if r == null:
			continue
		for p: ToolPiece in r.pieces:
			assert_not_null(p.model, "%s model" % p.piece_id)
			assert_false(p.grips.is_empty(), "%s grips" % p.piece_id)
			assert_gt(skeleton.find_bone(p.carry_bone), -1, "%s carry bone %s" % [p.piece_id, p.carry_bone])
			for g: ToolGrip in p.grips:
				assert_gt(skeleton.find_bone(g.hand_bone), -1, "%s hand" % p.piece_id)
				assert_not_null(g.pose, "%s pose" % p.piece_id)
			if p.holder != null:
				var holder: Node = p.holder.instantiate()
				for i: int in p.carried_count:
					assert_not_null(holder.find_child(String(p.socket_name(i)), true, false), "%s socket %d" % [p.piece_id, i])
				holder.free()
	assert_null(LIBRARY.find(&"spear"))


## The rig's _L bones are the Ronin's anatomical right (he faces -Y in Blender): main hand.
func test_sword_is_jian_right_ninjato_left() -> void:
	var r: ToolRigDef = LIBRARY.find(&"sword")
	assert_eq(r.piece(&"jian").grip().hand_bone, &"Hand_L")
	assert_eq(r.piece(&"ninjato").grip().hand_bone, &"Hand_R")


func test_grip_offsets_put_the_grip_socket_in_the_palm() -> void:
	# Shuriken are pinched at the index side, not held at the palm.
	for id: StringName in [&"kunai", &"sword", &"giant_shuriken"]:
		for p: ToolPiece in LIBRARY.find(id).pieces:
			var tool: Node3D = p.model.instantiate() as Node3D
			var grip_socket: Node3D = tool.find_child("Grip", true, false) as Node3D
			for g: ToolGrip in p.grips:
				var palm: Vector3 = mount.palm_offset_l if g.hand_bone == &"Hand_L" else mount.palm_offset_r
				var at: Vector3 = g.offset * grip_socket.position
				assert_lt(at.distance_to(palm), 0.005, "%s %s grip lands in the palm" % [p.piece_id, g.grip_name])
				assert_almost_eq(g.offset.basis.determinant(), 1.0, 0.001, "%s rigid" % p.piece_id)
			tool.free()


func test_equip_shows_carried_tools_on_their_bones() -> void:
	assert_true(mount.equip(&"kunai"))
	assert_eq(mount.equipped(), &"kunai")
	var carry: Node = skeleton.get_node("ToolCarry_Hips")
	assert_not_null(carry)
	assert_eq(_visible_carried(&"kunai"), 3)
	assert_false(mount.is_drawn(&"kunai"))


func test_draw_and_stow_move_the_tool_between_holster_and_hand() -> void:
	mount.equip(&"kunai")
	watch_signals(mount)
	var node: Node3D = mount.draw(&"kunai")
	assert_not_null(node)
	assert_eq(node.get_parent(), _hand(&"Hand_L"))
	assert_true(mount.is_drawn(&"kunai"))
	assert_eq(_visible_carried(&"kunai"), 2, "one kunai left the holster")
	assert_signal_emitted(mount, "tool_drawn")
	assert_eq(mount.grip_modifier().grip(&"L"), mount.current_grip(&"kunai").pose)
	mount.stow(&"kunai")
	assert_false(mount.is_drawn(&"kunai"))
	assert_eq(_visible_carried(&"kunai"), 3)
	assert_null(mount.grip_modifier().grip(&"L"), "hand opens")
	assert_signal_emitted(mount, "tool_stowed")


func test_kunai_switches_to_reverse_grip() -> void:
	mount.equip(&"kunai")
	mount.draw(&"kunai")
	var forward: Transform3D = mount.tool_node(&"kunai").transform
	mount.set_grip(&"kunai", &"reverse")
	assert_eq(mount.current_grip(&"kunai").grip_name, &"reverse")
	var blade_fwd: Vector3 = forward.basis.y
	var blade_rev: Vector3 = mount.tool_node(&"kunai").transform.basis.y
	assert_lt(blade_fwd.dot(blade_rev), -0.9, "the blade leaves the other side of the fist")


func test_sword_draws_both_blades() -> void:
	mount.equip(&"sword")
	mount.draw_all()
	assert_eq(mount.tool_node(&"jian").get_parent(), _hand(&"Hand_L"))
	assert_eq(mount.tool_node(&"ninjato").get_parent(), _hand(&"Hand_R"))
	assert_not_null(mount.grip_modifier().grip(&"R"))
	assert_not_null(mount.grip_modifier().grip(&"L"))
	mount.stow(&"ninjato")
	assert_null(mount.grip_modifier().grip(&"R"))
	assert_not_null(mount.grip_modifier().grip(&"L"), "the jian is still held")


func test_stock_limits_the_carried_copies() -> void:
	mount.equip(&"kunai")
	mount.set_stock(&"kunai", 1)
	assert_eq(_visible_carried(&"kunai"), 1)
	mount.draw(&"kunai")
	assert_eq(_visible_carried(&"kunai"), 0, "the last kunai is in the hand")
	mount.set_stock(&"kunai", -1)
	assert_eq(_visible_carried(&"kunai"), 2)
	mount.equip(&"shuriken")
	mount.set_stock(&"shuriken", 8)
	assert_eq(_visible_carried(&"shuriken"), 2, "the pouch shows two however many are held")


func test_giant_shuriken_swaps_folded_for_open_model() -> void:
	mount.equip(&"giant_shuriken")
	assert_eq(_visible_carried(&"giant_shuriken"), 1)
	var drawn: Node3D = mount.draw(&"giant_shuriken")
	assert_eq(_visible_carried(&"giant_shuriken"), 0, "the folded one leaves the back")
	assert_not_null(drawn.find_child("Wire", true, false))


func test_hook_wire_ties_the_palm_to_the_wire_socket() -> void:
	mount.equip(&"giant_shuriken")
	mount.draw(&"giant_shuriken")
	var wire := WireRope.new()
	add_child_autofree(wire)
	mount.hook_wire(wire)
	assert_eq(wire.start_target, mount.palm(&"Hand_L"))
	assert_eq(wire.end_target, mount.socket(&"giant_shuriken", &"Wire"))


func test_detach_hands_the_model_to_a_projectile() -> void:
	mount.equip(&"kunai")
	mount.draw(&"kunai")
	var world := Node3D.new()
	add_child_autofree(world)
	var thrown: Node3D = mount.detach(&"kunai", world)
	assert_eq(thrown.get_parent(), world)
	assert_false(mount.is_drawn(&"kunai"))
	assert_null(mount.grip_modifier().grip(&"L"))


func test_grip_pose_closes_the_fingers_over_the_clip() -> void:
	mount.equip(&"sword")
	mount.draw(&"jian")
	mount.grip_modifier().blend_time = 0.0001
	# Modifier poses only hold while the skeleton reports its update; read them there.
	var idx: int = skeleton.find_bone("Index2_L")  # the jian hand
	var left: int = skeleton.find_bone("Index2_R")
	var seen: Array[Quaternion] = []
	var grab := func() -> void:
		seen.clear()
		seen.append(skeleton.get_bone_pose_rotation(idx))
		seen.append(skeleton.get_bone_pose_rotation(left))
	skeleton.skeleton_updated.connect(grab)
	await wait_frames(4)
	await wait_physics_frames(2)
	skeleton.skeleton_updated.disconnect(grab)
	assert_eq(seen.size(), 2, "the skeleton updated")
	if seen.size() < 2:
		return
	var rest: Quaternion = skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
	var want: Quaternion = rest * mount.current_grip(&"jian").pose.joint_rotation(&"Index", 2)
	assert_gt(absf(seen[0].dot(want)), 0.999, "the jian hand takes the sword grip")
	assert_eq(mount.grip_modifier().weight(&"R"), 0.0)
	var rest_l: Quaternion = skeleton.get_bone_rest(left).basis.get_rotation_quaternion()
	assert_gt(absf(seen[1].dot(rest_l)), 0.999, "the off hand is untouched")


func test_follows_the_controller_tool() -> void:
	var ctrl := FakeController.new()
	add_child_autofree(ctrl)
	var m := ToolMount.new()
	m.controller = ctrl
	m.model_root = model
	mount.bind_model(null)
	add_child_autofree(m)
	assert_eq(m.equipped(), &"shuriken", "starts on the controller's tool")
	ctrl.tool_changed.emit(&"sword")
	assert_eq(m.equipped(), &"sword")


func _visible_carried(piece_id: StringName) -> int:
	return mount.carried_visible(piece_id)


func test_tool_moves_draw_their_piece_and_release_stows_it() -> void:
	mount.equip(&"kunai")
	assert_true(mount.use_for_move(&"kunai_link"), "the kunai link uses the kunai")
	assert_true(mount.is_drawn(&"kunai"))
	assert_false(mount.use_for_move(&"light_1"), "a kick is not a tool move")
	mount.stow_delay = 0.05
	mount.release()
	mount._process(0.02)
	assert_true(mount.is_drawn(&"kunai"), "held for stow_delay")
	mount._process(0.05)
	assert_false(mount.is_drawn(&"kunai"))
	assert_eq(mount.carried_visible(&"kunai"), 3)
