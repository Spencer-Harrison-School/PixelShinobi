extends SceneTree
## Live arena audition. Uses normal player attacks and confirmed-contact signals.
const TEXTURE: String = "res://render/animation_audition/hit_spark_mono.png"
var player: PlayerController
var world: Node3D
var camera: Camera3D
var label: Label
var enabled: bool = true
var sprites: Array[Sprite3D] = []
var ages: Array[float] = []
var contacts: int = 0
var spawned: int = 0
var active: bool = false
var verifying: bool = false
var output: String

func _initialize() -> void:
	call_deferred("_setup")

func _setup() -> void:
	verifying = "--verify" in OS.get_cmdline_user_args()
	output = ProjectSettings.globalize_path("res://../art/animation_audition/evidence")
	var scene: Node = load("res://rooms/arena_main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i: int in range(40):
		await process_frame
	world = scene.get_node("WorldViewport/ArenaWorld")
	player = world.get_node("Player") as PlayerController
	camera = scene.get_node("WorldViewport").get_camera_3d()
	camera.set_process(false)
	camera.set_physics_process(false)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	var center: Vector3 = player.global_position + Vector3.UP * 0.7
	camera.global_position = center + Vector3(0.0, 9.0, 9.0)
	camera.look_at(center)
	player.set_taijutsu_style(load("res://data/taijutsu/wind_step.tres"))
	player.confirmed_contact.connect(_contact)
	var bridge: Node = load("res://../art/animation_audition/input_bridge.gd").new()
	bridge.handle_input = _input_event
	root.add_child(bridge)
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	label = Label.new()
	label.position = Vector2(475, 650)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(label)
	active = true
	if verifying:
		await _verify()

func _input_event(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9:
			enabled = not enabled
		if event.keycode == KEY_ESCAPE:
			quit()

func _contact(event: Dictionary) -> void:
	contacts += 1
	if not enabled:
		return
	var sprite := Sprite3D.new()
	sprite.texture = load(TEXTURE)
	sprite.hframes = 8
	sprite.pixel_size = 0.028
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	world.add_child(sprite)
	var target: Node3D = event.get("target") as Node3D
	var position: Vector3 = event["position"]
	if is_instance_valid(target):
		var toward_player: Vector3 = player.global_position - target.global_position
		toward_player.y = 0.0
		position = target.global_position + Vector3.UP + toward_player.normalized() * 0.45
	sprite.global_position = position
	sprites.append(sprite)
	ages.append(0.0)
	spawned += 1
	print("LIVE contact=", contacts, " spark=", spawned, " position=", position)

func _process(delta: float) -> bool:
	if not active:
		return false
	for i: int in range(sprites.size() - 1, -1, -1):
		ages[i] += delta
		if ages[i] >= 8.0 / 14.0:
			sprites[i].queue_free()
			sprites.remove_at(i)
			ages.remove_at(i)
		else:
			sprites[i].frame = int(ages[i] * 14.0)
	label.text = "Live arena | F9 spark %s | contacts %d | sparks %d\nNormal movement and attack controls | Escape exits" % ["ON" if enabled else "OFF", contacts, spawned]
	return false

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _verify() -> void:
	world.get_node("EncounterDirector").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.queue_free()
	await physics_frame
	var dummy := TrainingDummy.new()
	world.add_child(dummy)
	dummy.global_position = player.global_position + Vector3(0.0, 0.0, -1.5)
	player.facing = Vector3.FORWARD
	var key := InputEventKey.new()
	key.keycode = KEY_F9
	key.pressed = true
	root.push_input(key)
	await process_frame
	assert(not enabled, "F9 Node input bridge failed")
	key = InputEventKey.new()
	key.keycode = KEY_F9
	key.pressed = false
	root.push_input(key)
	await process_frame
	key = InputEventKey.new()
	key.keycode = KEY_F9
	key.pressed = true
	root.push_input(key)
	await process_frame
	assert(enabled, "F9 enable failed")
	print("LIVE input bridge PASS")
	Input.action_press(GameInput.LIGHT)
	await physics_frame
	Input.action_release(GameInput.LIGHT)
	await _wait(0.25)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join("live_hit.png"))
	await _wait(1.2)
	assert(contacts > 0 and spawned == contacts, "Expected confirmed hit spark")
	enabled = false
	player.facing = Vector3.FORWARD
	dummy.global_position = player.global_position + Vector3(0.0, 0.0, -1.5)
	var prior_sparks: int = spawned
	var prior_contacts: int = contacts
	Input.action_press(GameInput.LIGHT)
	await physics_frame
	Input.action_release(GameInput.LIGHT)
	await _wait(1.2)
	assert(contacts > prior_contacts and spawned == prior_sparks, "Disabled spark still spawned")
	enabled = true
	var before: int = contacts
	dummy.global_position = player.global_position + Vector3(0.0, 0.0, -12.0)
	player.facing = Vector3.FORWARD
	Input.action_press(GameInput.LIGHT)
	await physics_frame
	Input.action_release(GameInput.LIGHT)
	await _wait(0.25)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join("live_whiff.png"))
	await _wait(0.8)
	assert(contacts == before and spawned == prior_sparks, "Whiff spawned a spark")
	print("LIVE hit/whiff PASS contacts=", contacts, " spawned=", spawned)
	quit()
