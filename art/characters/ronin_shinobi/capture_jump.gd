extends SceneTree
## T-130 normal-entry checks in the Shader Lab and actual slime arena.
var player: PlayerController
var world: Node3D
var output: String
var starts: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i: int in range(count):
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _image(name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name))

func _press_jump() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_C
	key.keycode = KEY_C
	key.pressed = true
	Input.parse_input_event(key)
	await physics_frame
	await physics_frame
	key = InputEventKey.new()
	key.physical_keycode = KEY_C
	key.keycode = KEY_C
	key.pressed = false
	Input.parse_input_event(key)

func _jump_time(time: float) -> void:
	for i: int in range(180):
		if not player._jump_active or player._jump_elapsed >= time:
			return
		await physics_frame
	assert(false, "Jump clock did not advance to sample")

func _settle() -> void:
	for i: int in range(180):
		if not player._jump_active and player.state == PlayerController.State.MOVE and player.is_on_floor():
			return
		await physics_frame
	assert(false, "Player did not settle")

func _swipe_case(delay: float, expect_damage: bool, name: String) -> void:
	await _settle()
	player.health = player.max_health
	player.clear_impact_slowdown()
	player.velocity = Vector3.ZERO
	var definition: EnemyDef = load("res://data/enemies/slime/green_enemy.tres")
	var slime: Slime = definition.scene.instantiate() as Slime
	slime.definition = definition
	slime.target = player
	slime.position = player.position + Vector3(0.0, 0.0, -1.4)
	world.add_child(slime)
	for i: int in range(180):
		if slime.state == Grunt.State.WINDUP:
			break
		await physics_frame
	assert(slime.state == Grunt.State.WINDUP, "Slime never wound up")
	var delay_reached: bool = false
	for i: int in range(180):
		var attack_time: float = slime.attack_progress() * definition.telegraph_time
		if slime.state == Grunt.State.LUNGE:
			attack_time = definition.telegraph_time + slime.attack_progress() * definition.attack_active_time
		if attack_time >= delay:
			delay_reached = true
			break
		await physics_frame
	assert(delay_reached, "Swipe delay was never reached")
	var began: bool = player.start_jump()
	assert(began or expect_damage, "Jump did not start for " + name)
	for i: int in range(180):
		if slime.state == Grunt.State.LUNGE and slime.attack_progress() >= 0.4:
			break
		await physics_frame
	assert(slime.state == Grunt.State.LUNGE, "Active swipe was never observed")
	await _image(name + ".png")
	for i: int in range(180):
		if slime.state == Grunt.State.RECOVER:
			break
		await physics_frame
	assert(slime.state == Grunt.State.RECOVER, "Swipe never completed")
	var damaged: bool = player.health < player.max_health
	assert(damaged == expect_damage, "Swipe timing mismatch " + name)
	print("JUMP swipe ", name, " PASS damage=", damaged)
	slime.queue_free()
	await _frames(4)
	await _settle()

func _ceiling(height: float) -> StaticBody3D:
	var obstacle := StaticBody3D.new()
	obstacle.collision_layer = JutsuShape.LAYER_WORLD
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 0.1, 4.0)
	collision.shape = box
	obstacle.add_child(collision)
	world.add_child(obstacle)
	obstacle.global_position = player.global_position + Vector3(0.0, height, 0.0)
	return obstacle

func _run() -> void:
	output = ProjectSettings.globalize_path("res://../art/characters/ronin_shinobi/review/jump")
	DirAccess.make_dir_recursive_absolute(output)
	var lab: Node = load("res://render/shader_lab.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	await _frames(35)
	var controller: ShaderLabController = lab.get_node("WorldViewport/LabWorld")
	var model: Node3D = controller.prepare_model_capture()
	controller.set_ui_visible(false)
	var camera: ThirdPersonCamera = controller.camera_controller as ThirdPersonCamera
	camera.follow_target = controller.model_turntable
	camera.focus_height = 1.2
	camera.arm_length = 4.8
	for clip: StringName in [&"jump_takeoff", &"jump_air", &"jump_land"]:
		assert(controller._anim_player.has_animation(clip))
		controller._anim_player.play(clip)
		controller._anim_player.speed_scale = 0.0
		controller._anim_player.seek(controller._anim_player.get_animation(clip).length * 0.45, true)
		model.position.y = 1.05 if clip == &"jump_air" else 0.0
		await _image(String(clip) + ".png")
	lab.queue_free()
	await _frames(4)
	var arena: Node = load("res://rooms/arena_main.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await _frames(35)
	world = arena.get_node("WorldViewport/ArenaWorld")
	world.get_node("EncounterDirector").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.queue_free()
	player = world.get_node("Player") as PlayerController
	player._set_state(PlayerController.State.MOVE)
	player.clear_impact_slowdown()
	await _wait(0.2)
	assert(player.is_on_floor())
	assert(InputMap.action_get_events(GameInput.JUMP).size() == 2)
	player.jump_started.connect(func() -> void: starts += 1)
	var base_y: float = player.global_position.y
	var shadow_y: float = player.get_node("ContactShadow").global_position.y
	print("JUMP preflight state=", player.state, " floor=", player.is_on_floor(), " enabled=", player.enable_player_input, " menu=", player.menu_blocks_input(), " ceiling=", player._jump_ceiling_clearance())
	await _press_jump()
	assert(player.state == PlayerController.State.JUMP)
	assert(not player.start_jump(), "Repeated air jump accepted")
	assert(not player.start_dash() and not player.trigger_light_attack() and not player.trigger_tool_link())
	Input.action_press("move_right")
	var start_position: Vector3 = player.global_position
	await _jump_time(0.35)
	assert(player.get_jump_height() > 0.8)
	assert(player.global_position.distance_to(start_position) > 0.2)
	assert(absf(player.global_position.y - base_y) < 0.05)
	assert(absf(player.get_node("ContactShadow").global_position.y - shadow_y) < 0.05)
	Input.action_release("move_right")
	player.take_hit(Hit.make(1.0))
	assert(player.state == PlayerController.State.HIT_STUN and player.get_jump_height() > 0.0)
	await _settle()
	assert(player.get_jump_height() == 0.0 and player.state == PlayerController.State.MOVE)
	assert(starts == 1)
	var button := InputEventJoypadButton.new()
	button.device = 0
	button.button_index = JOY_BUTTON_LEFT_STICK
	button.pressed = true
	Input.parse_input_event(button)
	await physics_frame
	await physics_frame
	button = InputEventJoypadButton.new()
	button.device = 0
	button.button_index = JOY_BUTTON_LEFT_STICK
	Input.parse_input_event(button)
	assert(player._jump_active, "L3 event did not start jump")
	await _settle()
	print("JUMP motion PASS C-and-L3-events input repeat-lock air-steering stable-ground-shadow airborne-hit landing")
	await _swipe_case(0.28, false, "on_time")
	await _swipe_case(0.0, true, "too_early")
	await _swipe_case(0.74, true, "too_late")
	player._reset_jump()
	player._set_state(PlayerController.State.MOVE)
	await _wait(0.1)
	var ceiling: StaticBody3D = _ceiling(2.1)
	await physics_frame
	await physics_frame
	assert(player.start_jump())
	await _wait(0.35)
	assert(player.get_jump_height() < 0.4, "Ceiling did not limit jump")
	player._reset_jump()
	player._set_state(PlayerController.State.MOVE)
	ceiling.queue_free()
	await physics_frame
	await physics_frame
	ceiling = _ceiling(1.755)
	await physics_frame
	await physics_frame
	assert(not player.start_jump(), "Ceiling within margin allowed full jump")
	ceiling.queue_free()
	await _wait(0.1)
	player.global_position.y += 2.0
	await physics_frame
	await physics_frame
	assert(not player.is_on_floor() and not player.start_jump(), "Off-floor jump accepted")
	await _settle()
	assert(player.start_jump())
	await _wait(0.25)
	player.take_hit(Hit.make(999.0))
	assert(player.state == PlayerController.State.DEAD and player.get_jump_height() == 0.0)
	print("JUMP lifecycle PASS ceiling very-low-ceiling off-floor death")
	quit()
