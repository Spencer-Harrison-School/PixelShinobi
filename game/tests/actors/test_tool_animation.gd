extends GutTest
## T-096 onward: authored tool clips are in the model, the tool moves play them with the tool in
## the main hand, and the chain still resumes after them.

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const MODEL: PackedScene = preload("res://actors/player/model/shinobi_mage.glb")

var world: Node3D
var player: PlayerController


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	player = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	world.add_child(player)
	player.set_physics_process(false)


func test_tool_clips_are_baked_and_listed() -> void:
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child_autofree(model)
	var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	assert_true(anim.has_animation(&"tool_kunai_link"))
	assert_true(AnimationCatalog.all_clips().has(&"tool_kunai_link"))
	assert_eq(NinjaToolDef.find(&"kunai").link_move.animation, &"tool_kunai_link")


func test_kunai_link_plays_its_clip_with_the_kunai_in_the_main_hand() -> void:
	player.set_ninja_tool(&"kunai")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_eq(mount.equipped(), &"kunai")
	assert_true(player.trigger_tool_link())
	assert_eq(player.animator.current_animation_name(), &"tool_kunai_link")
	assert_true(mount.is_drawn(&"kunai"), "the kunai comes out for the link")
	assert_eq(mount.current_grip(&"kunai").hand_bone, &"Hand_L", "the Ronin's right hand")
	assert_eq(mount.carried_visible(&"kunai"), 2)


func test_kunai_link_is_heavier_than_a_light_and_the_chain_resumes() -> void:
	var link: TaijutsuMove = NinjaToolDef.find(&"kunai").link_move
	var light: TaijutsuMove = player.taijutsu_style.moves[0]
	assert_gt(link.startup + link.active + link.recovery, light.startup + light.active + light.recovery)
	assert_gt(link.damage, light.damage)
	player.set_ninja_tool(&"kunai")
	assert_true(player.trigger_light_attack())
	player.taijutsu.advance(player.taijutsu.current_move.total_time() + 0.01)
	assert_true(player.trigger_tool_link())
	player.taijutsu.advance(link.total_time() + 0.01)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[1], "X -> Y -> X resumes at light 2")


func _thrown() -> NinjaToolProjectile:
	for node: Node in world.get_children():
		if node is NinjaToolProjectile:
			return node as NinjaToolProjectile
	return null


func test_kunai_throw_releases_the_drawn_kunai_from_the_hand() -> void:
	player.set_ninja_tool(&"kunai")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_eq(mount.carried_visible(&"kunai"), 3)
	assert_true(player.trigger_tool_throw())
	assert_eq(player.animator.current_animation_name(), &"tool_kunai_throw")
	assert_true(mount.is_drawn(&"kunai"), "the kunai is in hand for the wind-up")
	assert_eq(mount.carried_visible(&"kunai"), 2)
	var hand_at: Vector3 = mount.socket(&"kunai", &"Grip").global_position
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	var projectile: NinjaToolProjectile = _thrown()
	assert_not_null(projectile, "released on the active frame")
	if projectile == null:
		return
	projectile.set_physics_process(false)
	assert_false(mount.is_drawn(&"kunai"), "the hand lets go")
	assert_not_null(projectile.find_child("kunai", false, false), "the real kunai flies")
	var flat := Vector2(projectile.global_position.x - hand_at.x, projectile.global_position.z - hand_at.z)
	assert_lt(flat.length(), 0.001, "leaves from the hand")
	assert_almost_eq(projectile.global_position.y, player.tool_definition.projectile_height, 0.001)
	assert_eq(mount.carried_visible(&"kunai"), 2, "two left in the holster")


func test_holster_follows_ammo() -> void:
	player.set_ninja_tool(&"kunai")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	player.tool_ammo.spend()
	player.tool_ammo.spend()
	assert_eq(mount.carried_visible(&"kunai"), 1)
	player.tool_ammo.advance(player.tool_definition.recharge_time + 0.01)
	assert_eq(mount.carried_visible(&"kunai"), 3, "recharged items come back to the holster")


func test_kunai_throw_clip_is_baked_and_timed() -> void:
	var throw: TaijutsuMove = NinjaToolDef.find(&"kunai").b_move
	assert_eq(throw.animation, &"tool_kunai_throw")
	assert_true(AnimationCatalog.all_clips().has(&"tool_kunai_throw"))
	assert_almost_eq(throw.animation_contact, 0.4, 0.001, "release frame of the clip")


func after_each() -> void:
	for action: StringName in [GameInput.WIRE, &"aim_right", &"move_right"]:
		Input.action_release(action)


func test_giant_shuriken_clips_are_baked_and_listed() -> void:
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child_autofree(model)
	var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var catalog: Array[StringName] = AnimationCatalog.all_clips()
	for clip: StringName in [&"tool_giant_sweep", &"tool_giant_throw", &"tool_giant_catch", &"tool_giant_wire_hold"]:
		assert_true(anim.has_animation(clip), "GLB contains %s" % clip)
		assert_true(catalog.has(clip), "AnimationCatalog lists %s" % clip)
	var tool: NinjaToolDef = NinjaToolDef.find(&"giant_shuriken")
	assert_eq(tool.link_move.animation, &"tool_giant_sweep")
	assert_almost_eq(tool.link_move.animation_contact, 0.3, 0.001)
	assert_almost_eq(tool.link_move.animation_recovery, 0.56, 0.001)
	assert_eq(tool.b_move.animation, &"tool_giant_throw")
	assert_almost_eq(tool.b_move.animation_contact, 0.4, 0.001)
	assert_almost_eq(tool.b_move.animation_recovery, 0.5, 0.001)


func test_giant_shuriken_sweep_uses_hub_grip_and_resumes_chain() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_eq(mount.carried_visible(&"giant_shuriken"), 1)
	assert_true(player.trigger_light_attack())
	player.taijutsu.advance(player.taijutsu.current_move.total_time() + 0.01)
	assert_true(player.trigger_tool_link())
	assert_eq(player.animator.current_animation_name(), &"tool_giant_sweep")
	assert_true(mount.is_drawn(&"giant_shuriken"), "giant shuriken drawn for sweep")
	assert_eq(mount.current_grip(&"giant_shuriken").grip_name, &"hub")
	assert_eq(mount.current_grip(&"giant_shuriken").hand_bone, &"Hand_L")
	assert_eq(mount.carried_visible(&"giant_shuriken"), 0)
	player.taijutsu.advance(player.tool_definition.link_move.total_time() + 0.01)
	assert_true(player.trigger_light_attack())
	assert_eq(player.taijutsu.current_move, player.taijutsu_style.moves[1], "X -> Y -> X resumes at light 2")


func test_giant_shuriken_throw_releases_real_model_and_catch_plays_on_return() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_true(player.trigger_tool_throw())
	assert_eq(player.animator.current_animation_name(), &"tool_giant_throw")
	assert_true(mount.is_drawn(&"giant_shuriken"), "held in hand during wind-up")
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	var projectile: GiantShurikenProjectile = _thrown() as GiantShurikenProjectile
	assert_not_null(projectile, "released on active frame")
	if projectile == null:
		return
	projectile.set_physics_process(false)
	assert_false(mount.is_drawn(&"giant_shuriken"), "hand lets go on release")
	var visual: Node3D = projectile.find_child("giant_shuriken", false, false) as Node3D
	assert_not_null(visual, "real giant_shuriken.glb flies")
	assert_eq(projectile.wire_rope().start_target, mount.palm(&"Hand_L"), "wire starts at throwing hand palm")
	assert_eq(projectile.wire_rope().end_target, visual.find_child("Wire", true, false), "wire ends at tool Wire socket")
	# Finish the throw move into Move, then recall and catch.
	player.taijutsu.advance(player.tool_definition.b_move.total_time())
	assert_eq(player.state, PlayerController.State.MOVE)
	projectile.step(0.3)
	projectile.begin_return()
	projectile.step(0.5)
	assert_eq(player.tool_ammo.available(), 1, "caught shuriken restores ammo")
	assert_true(mount.is_drawn(&"giant_shuriken"), "caught back into the hand")
	assert_eq(player.animator.current_animation_name(), &"tool_giant_catch")
	assert_true(player.animator.is_weave_layered(), "catch plays on upper-body layer")
	player.animator.tick(0.4)
	assert_false(player.animator.is_weave_layered(), "catch finishes cleanly back to locomotion")


func test_giant_shuriken_wire_hold_layers_over_locomotion_with_steer_and_wire_on_hand() -> void:
	player.set_ninja_tool(&"giant_shuriken")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_true(player.trigger_tool_throw())
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	var projectile: GiantShurikenProjectile = _thrown() as GiantShurikenProjectile
	assert_not_null(projectile)
	if projectile == null:
		return
	player.taijutsu.advance(player.tool_definition.b_move.total_time())
	player.enable_player_input = true
	Input.action_press(GameInput.WIRE)
	Input.action_press(&"aim_right")
	Input.action_press(&"move_right")
	player.step_simulation(1.0 / 60.0, false)
	assert_true(player.animator.is_wire_holding(), "LT enters wire-steer hold stance")
	assert_eq(player.animator.current_animation_name(), &"tool_giant_wire_hold")
	assert_true(player.animator.is_weave_layered(), "wire hold layers over locomotion")
	assert_gt(player.velocity.x, 0.0, "legs keep running while holding wire")
	assert_gt(player.animator.wire_steer_offset().length(), 0.0, "upper body leans toward steer direction")
	assert_true(projectile.wire_rope().visible, "wire is visible while held")
	assert_eq(projectile.wire_rope().start_target, mount.palm(&"Hand_L"), "wire stays pinned to throwing hand")
	Input.action_release(GameInput.WIRE)
	player.step_simulation(1.0 / 60.0, false)
	assert_false(player.animator.is_wire_holding(), "releasing LT exits wire-steer hold")

func test_shuriken_slash_is_quick_and_draws_a_star_in_the_main_hand() -> void:
	var slash: TaijutsuMove = NinjaToolDef.find(&"shuriken").link_move
	var stab: TaijutsuMove = NinjaToolDef.find(&"kunai").link_move
	assert_eq(slash.animation, &"tool_shuriken_slash")
	assert_true(AnimationCatalog.all_clips().has(&"tool_shuriken_slash"))
	assert_lt(slash.recovery, stab.recovery, "shorter recovery than the kunai link")
	assert_lt(slash.total_time(), stab.total_time())
	player.set_ninja_tool(&"shuriken")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_true(player.trigger_tool_link())
	assert_eq(player.animator.current_animation_name(), &"tool_shuriken_slash")
	assert_true(mount.is_drawn(&"shuriken"))
	assert_eq(mount.current_grip(&"shuriken").grip_name, &"pinch")
	assert_eq(mount.current_grip(&"shuriken").hand_bone, &"Hand_L")


func test_tool_strikes_come_from_the_hand_that_holds_the_tool() -> void:
	for tool_id: StringName in [&"kunai", &"shuriken"]:
		var tool: NinjaToolDef = NinjaToolDef.find(tool_id)
		assert_eq(tool.link_move.striking_bone, &"Hand_L", "%s link" % tool_id)
		assert_eq(tool.b_move.striking_bone, &"Hand_L", "%s throw" % tool_id)


func test_shuriken_throw_flies_the_star_flat_and_spinning() -> void:
	player.set_ninja_tool(&"shuriken")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_true(player.trigger_tool_throw())
	assert_eq(player.animator.current_animation_name(), &"tool_shuriken_throw")
	assert_true(mount.is_drawn(&"shuriken"))
	player.taijutsu.advance(player.tool_definition.b_move.startup + 0.001)
	var projectile: NinjaToolProjectile = _thrown()
	assert_not_null(projectile)
	if projectile == null:
		return
	projectile.set_physics_process(false)
	var star: Node3D = projectile.find_child("shuriken", false, false) as Node3D
	assert_not_null(star, "the real star flies")
	if star == null:
		return
	assert_gt(star.global_basis.y.normalized().dot(Vector3.UP), 0.99, "flat: its face points up")
	var before: Basis = star.basis
	projectile.step(1.0 / 60.0)
	assert_gt(star.basis.x.angle_to(before.x), 0.3, "spins in flight")
	assert_gt(star.global_basis.y.normalized().dot(Vector3.UP), 0.99, "still flat while spinning")


func test_shuriken_throws_chain_back_to_back() -> void:
	player.set_ninja_tool(&"shuriken")
	var throw: TaijutsuMove = player.tool_definition.b_move
	assert_true(throw.total_time() < 0.25, "short enough to spam")
	for i: int in 3:
		assert_true(player.trigger_tool_throw(), "throw %d" % i)
		assert_eq(player.animator.current_animation_name(), &"tool_shuriken_throw")
		player.taijutsu.advance(throw.total_time() + 0.001)
	assert_eq(player.tool_ammo.available(), player.tool_definition.ammo_count - 3)


func test_sword_strike_draws_both_blades_and_reaches() -> void:
	var strike: TaijutsuMove = NinjaToolDef.find(&"sword").link_move
	assert_eq(strike.animation, &"tool_sword_strike")
	assert_true(AnimationCatalog.all_clips().has(&"tool_sword_strike"))
	assert_eq(strike.striking_bone, &"Hand_L", "the jian hand")
	assert_gt(strike.total_time(), NinjaToolDef.find(&"kunai").link_move.total_time(), "commitment over speed")
	player.set_ninja_tool(&"sword")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	assert_true(player.trigger_tool_link())
	assert_eq(player.animator.current_animation_name(), &"tool_sword_strike")
	assert_true(mount.is_drawn(&"jian"))
	assert_true(mount.is_drawn(&"ninjato"), "the ninjato stays in guard in the off hand")
	assert_eq(mount.current_grip(&"jian").hand_bone, &"Hand_L")
	assert_eq(mount.current_grip(&"ninjato").hand_bone, &"Hand_R")


func test_sword_grips_lie_diagonally_across_the_palm() -> void:
	var rig: ToolRigDef = (load("res://actors/tools/rig/tool_rigs.tres") as ToolRigLibrary).find(&"sword")
	for id: StringName in [&"jian", &"ninjato"]:
		var blade: Vector3 = rig.piece(id).grip().offset.basis.y.normalized()
		var toward_fingers: float = rad_to_deg(asin(clampf(blade.y, -1.0, 1.0)))
		assert_almost_eq(toward_fingers, 35.0, 0.5, "%s blade tilts toward the fingertips" % id)


func test_twin_spin_plays_start_loop_and_end_by_phase() -> void:
	var spin: TaijutsuMove = NinjaToolDef.find(&"sword").b_move
	assert_eq(spin.animation, &"tool_sword_spin")
	for clip: StringName in [&"tool_sword_spin_start", &"tool_sword_spin", &"tool_sword_spin_end"]:
		assert_true(AnimationCatalog.all_clips().has(clip), String(clip))
	player.set_ninja_tool(&"sword")
	var mount: ToolMount = player.get_node("ToolMount") as ToolMount
	var anim: AnimationPlayer = player.get_node("Visual/ShinobiMage").find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var loop: float = anim.get_animation(&"tool_sword_spin").length
	assert_almost_eq(spin.active / loop, 2.0, 0.05, "two full turns while active")
	assert_true(player.trigger_tool_throw())
	assert_true(mount.is_drawn(&"jian") and mount.is_drawn(&"ninjato"), "both blades out")
	var phases: Array[Dictionary] = [
		{"at": spin.startup * 0.5, "clip": &"tool_sword_spin_start"},
		{"at": spin.startup + spin.active * 0.3, "clip": &"tool_sword_spin"},
		{"at": spin.startup + spin.active + spin.recovery * 0.5, "clip": &"tool_sword_spin_end"},
	]
	for p: Dictionary in phases:
		player.animator.sync_move(spin, float(p["at"]), 0.0)
		assert_eq(anim.current_animation, p["clip"] as StringName, "at %.2f s" % float(p["at"]))
	# The loop wraps: the same pose a full turn later.
	player.animator.sync_move(spin, spin.startup + 0.05, 0.0)
	var a: float = anim.current_animation_position
	player.animator.sync_move(spin, spin.startup + 0.05 + loop, 0.0)
	assert_almost_eq(anim.current_animation_position, a, 0.001)
