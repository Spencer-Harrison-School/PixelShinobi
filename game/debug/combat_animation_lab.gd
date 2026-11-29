class_name CombatAnimationLab
extends Control
## Repeatable actual-model lab; controller inputs remain the game's logical actions.
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const STYLE: VisualStyleProfile = preload("res://render/default_visual_style_profile.tres")
const FIREFLIES: PackedScene = preload("res://render/fireflies/firefly_field.tscn")
var renderer: PixelRenderController
var world: Node3D
var player: PlayerController
var target: Grunt
var camera: PixelCameraController
var status: Label
var _style_picker: OptionButton
var _loop_toggle: CheckButton
var _resolution_toggle: CheckButton
var move_picker: OptionButton
var hitbox: MeshInstance3D
var _style: TaijutsuStyle
var _preview_move: TaijutsuMove
var _preview_time: float = 0.0
var _loop: bool = false
var _pattern: String = "LLHLHHLL"
var _pattern_index: int = 0
var _freeze_target: bool = true
var _samples: Array[float] = []
var _overlay: bool = true
var _infusion_label: Label
var _capture_path: String = ""
var _capture_frames: int = 0

func _ready() -> void:
	renderer = PixelRenderController.new()
	renderer.style_profile = STYLE.duplicate() as VisualStyleProfile
	renderer.style_profile.camera_pitch_degrees = 43.0
	renderer.style_profile.ortho_size = 7.0
	renderer.forward_world_input = true
	add_child(renderer)
	renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world = Node3D.new()
	renderer.get_world_viewport().add_child(world)
	_build_stage()
	player = PLAYER.instantiate() as PlayerController
	world.add_child(player)
	player.apply_style_profile(renderer.style_profile)
	player.position = Vector3(-0.6, 0.0, 0.0)
	player.aim = Vector3.RIGHT
	player.facing = Vector3.RIGHT
	_build_target()
	_build_ui()
	set_style(0)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			_capture_path = argument.trim_prefix("--capture=")
		if argument == "--low-res":
			renderer.set_internal_resolution(Vector2i(320, 180))
			_resolution_toggle.set_pressed_no_signal(true)
		if argument == "--wing-chun":
			set_style(1)
		if argument == "--infused":
			player.cast_jutsu_slot(1)
		if argument == "--auto":
			_loop = true
			_loop_toggle.set_pressed_no_signal(true)
			player.enable_player_input = false

func _build_stage() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.09, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.85)
	env.ambient_light_energy = 0.6
	environment.environment = env
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -35, 0)
	light.light_color = Color(1.0, 0.85, 0.67)
	light.shadow_enabled = true
	world.add_child(light)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(30, 0.2, 30)
	collision.shape = shape
	collision.position.y = -0.1
	floor_body.add_child(collision)
	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = shape.size
	floor_mesh.mesh = box
	floor_mesh.position.y = -0.1
	var material := StylizedMaterial.new()
	material.base_color = Color(0.23, 0.29, 0.33)
	floor_mesh.material_override = material
	floor_body.add_child(floor_mesh)
	world.add_child(floor_body)
	var focus := Node3D.new()
	focus.position.y = 0.7
	world.add_child(focus)
	camera = PixelCameraController.new()
	camera.style_profile = renderer.style_profile
	camera.camera_rig = focus
	camera.follow_offset_distance = 14.0
	world.add_child(camera)
	camera.make_current()
	var fireflies: PixelFireflies = FIREFLIES.instantiate() as PixelFireflies
	fireflies.field_size = Vector3(11.0, 1.65, 7.0)
	world.add_child(fireflies)
	EnvironmentLightingController.attach_to_stage(world, environment, light, renderer.style_profile, fireflies)
	hitbox = MeshInstance3D.new()
	hitbox.mesh = BoxMesh.new()
	var overlay_material := StandardMaterial3D.new()
	overlay_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay_material.albedo_color = Color(1, 0.7, 0.15, 0.18)
	hitbox.material_override = overlay_material
	world.add_child(hitbox)

func _build_target() -> void:
	var definition: EnemyDef = load("res://data/enemies/sparring_partner.tres") as EnemyDef if ResourceLoader.exists("res://data/enemies/sparring_partner.tres") else load("res://data/enemies/grunt.tres") as EnemyDef
	target = definition.scene.instantiate() as Grunt
	target.definition = definition.duplicate() as EnemyDef
	target.definition.max_health = 10000.0
	target.target = player
	world.add_child(target)
	target.position = Vector3(0.65, 0, 0)
	_set_target_ai(not _freeze_target)

func _build_ui() -> void:
	var layer: CanvasLayer = renderer.get_ui_layer()
	var panel := VBoxContainer.new()
	panel.position = Vector2(18, 16)
	panel.add_theme_constant_override("separation", 6)
	layer.add_child(panel)
	var title := Label.new()
	title.text = "MARTIAL ARTS LAB"
	panel.add_child(title)
	var styles := OptionButton.new()
	_style_picker = styles
	styles.add_item("Wind Step — kicks")
	styles.add_item("Gentle Palm — palms")
	styles.item_selected.connect(set_style)
	panel.add_child(styles)
	move_picker = OptionButton.new()
	move_picker.add_item("Live combat")
	move_picker.item_selected.connect(_select_preview)
	panel.add_child(move_picker)
	var loop_button := CheckButton.new()
	_loop_toggle = loop_button
	loop_button.text = "Repeat LLHLHHLL"
	loop_button.toggled.connect(func(value: bool) -> void:
		_loop = value
		_reset())
	panel.add_child(loop_button)
	var freeze := CheckButton.new()
	freeze.text = "Freeze target AI"
	freeze.button_pressed = true
	freeze.toggled.connect(func(value: bool) -> void:
		_freeze_target = value
		if is_instance_valid(target):
			_set_target_ai(not value))
	panel.add_child(freeze)
	var distance := HSlider.new()
	distance.min_value = 0.5
	distance.max_value = 3.0
	distance.step = 0.1
	distance.value = 1.25
	distance.custom_minimum_size.x = 230
	distance.value_changed.connect(func(value: float) -> void:
		if is_instance_valid(target):
			target.position = player.position + Vector3(value, 0, 0))
	panel.add_child(distance)
	var speed := OptionButton.new()
	for item: String in ["1x playback", "0.25x playback", "0.1x playback"]:
		speed.add_item(item)
	speed.item_selected.connect(func(index: int) -> void: Engine.time_scale = [1.0, 0.25, 0.1][index])
	panel.add_child(speed)
	var resolution := CheckButton.new()
	_resolution_toggle = resolution
	resolution.text = "320 × 180"
	resolution.toggled.connect(func(value: bool) -> void: renderer.set_internal_resolution(Vector2i(320, 180) if value else Vector2i(640, 360)))
	panel.add_child(resolution)
	var overlays := CheckButton.new()
	overlays.text = "Hitbox overlay"
	overlays.button_pressed = true
	overlays.toggled.connect(func(value: bool) -> void: _overlay = value)
	panel.add_child(overlays)
	var natures := OptionButton.new()
	for name: String in ["Ember", "Tide", "Spark", "Stone", "Gale"]:
		natures.add_item(name)
	natures.item_selected.connect(func(index: int) -> void: player.set_nature(load("res://data/natures/%s.tres" % ["ember", "tide", "spark", "stone", "gale"][index]) as Nature))
	panel.add_child(natures)
	var wall_btn := Button.new()
	wall_btn.text = "Cast Wall (LB / Q)"
	wall_btn.pressed.connect(func() -> void: player.cast_jutsu_slot(0))
	panel.add_child(wall_btn)
	var infuse_btn := Button.new()
	infuse_btn.text = "Cast Infusion (RB / E)"
	infuse_btn.pressed.connect(func() -> void: player.cast_jutsu_slot(1))
	panel.add_child(infuse_btn)
	var word_btn := Button.new()
	word_btn.text = "Weave Nature Chakra Word"
	word_btn.pressed.connect(_weave_active_word)
	panel.add_child(word_btn)
	_infusion_label = Label.new()
	panel.add_child(_infusion_label)
	var reset := Button.new()
	reset.text = "Reset encounter"
	reset.pressed.connect(_reset)
	panel.add_child(reset)
	status = Label.new()
	status.position = Vector2(18, 570)
	status.add_theme_font_size_override("font_size", 14)
	layer.add_child(status)

func set_style(index: int) -> void:
	_style_picker.select(index)
	_style = load("res://data/taijutsu/gentle_palm.tres" if index == 1 else "res://data/taijutsu/wind_step.tres") as TaijutsuStyle
	player.set_taijutsu_style(_style)
	move_picker.clear()
	move_picker.add_item("Live combat")
	for move: TaijutsuMove in _style.moves:
		move_picker.add_item(move.display_name)
	_select_preview(0)

func _select_preview(index: int) -> void:
	_preview_move = null if index == 0 else _style.moves[index - 1]
	_preview_time = 0.0
	player.taijutsu.cancel_all()
	player.state = PlayerController.State.MOVE
	player.set_physics_process(_preview_move == null)
	if _preview_move != null:
		player.animator.play_move(_preview_move)

func _reset() -> void:
	_select_preview(0)
	player.position = Vector3(-0.6, 0, 0)
	player.velocity = Vector3.ZERO
	player.health = player.max_health
	player.aim = Vector3.RIGHT
	player.facing = Vector3.RIGHT
	_pattern_index = 0
	player.chakra_word.clear()
	player.infusion.clear()
	if is_instance_valid(target):
		target.queue_free()
	_build_target()

func _process(delta: float) -> void:
	_samples.append(delta / maxf(Engine.time_scale, 0.001) * 1000.0)
	if _samples.size() > 600:
		_samples.pop_front()
	if _preview_move != null:
		_preview_time = fmod(_preview_time + delta, _preview_move.total_time() + 0.35)
		player.animator.sync_move(_preview_move, minf(_preview_time, _preview_move.total_time()), delta)
	elif _loop and player.state != PlayerController.State.DEAD and (not player.taijutsu.is_attacking() or player.taijutsu.is_cancel_window_open()):
		if _pattern[_pattern_index % _pattern.length()] == "H":
			player.trigger_heavy_press()
		else:
			player.trigger_light_attack()
		_pattern_index += 1
	if _loop and player.position.x > 2.5:
		_reset()
	var move: TaijutsuMove = _preview_move if _preview_move != null else player.taijutsu.current_move
	hitbox.visible = _overlay and move != null
	if move != null:
		(hitbox.mesh as BoxMesh).size = move.hitbox_size
		hitbox.global_transform = MeleeHitbox.hitbox_transform(player.global_position, player._strike_aim, move)
		hitbox.global_position = player.animator.strike_position(move.striking_bone)
	_infusion_label.text = "Word: %s | infusion %.1fs" % [player.chakra_word.active_word.display_name if player.chakra_word.is_active() else "none", player.infusion.remaining]
	var sorted: Array[float] = _samples.duplicate()
	sorted.sort()
	var median: float = sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0
	var p95: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.95))] if not sorted.is_empty() else 0.0
	status.text = "Style: %s | stance: %s | distance: %.2f
Move: %s | phase: %s | time: %.3f
Aim %s | strike %s | velocity %s
Chakra %.1f | median / p95 frame %.2f / %.2f ms
X / LMB light · Y / RMB heavy · A / Space dodge · WASD move
Shader/render pipeline uses Forward+ and nearest pixel upscale." % [_style.display_name, player.taijutsu.stance, player.taijutsu.context_distance, move.id if move != null else &"idle", player.taijutsu.phase, player.taijutsu.move_elapsed, player.aim, player._strike_aim, player.velocity, player.chakra_bar.current, median, p95]
	if not _capture_path.is_empty():
		_capture_frames += 1
		if _capture_frames == 90:
			_capture.call_deferred()

func _capture() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_capture_path)
	print("LAB_CAPTURE: ", _capture_path)
	get_tree().quit()

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _set_target_ai(enabled: bool) -> void:
	if target.has_method("set_ai_enabled"):
		target.call("set_ai_enabled", enabled)
	else:
		target.set_physics_process(enabled)


func _weave_active_word() -> void:
	if player.state != PlayerController.State.MOVE:
		return
	var words: Array[ChakraWordDef] = player.available_chakra_words()
	if words.is_empty():
		return
	var weave := WeaveResult.new()
	weave.right = words[0].recipe.duplicate()
	player.resolve_weave_result(weave)
