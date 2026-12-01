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
