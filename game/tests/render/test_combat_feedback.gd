extends GutTest

class ContactRecorder extends ImpactFeedback:
	var sounds: Array[AudioStream] = []
	func contact(_at: Vector3, _direction: Vector3, _heavy: bool, _color: Color, sample: AudioStream = null, _detail: Dictionary = {}) -> void:
		if sample != null:
			sounds.append(sample)

class Target extends CharacterBody3D:
	var hits: int = 0
	func take_hit(_hit: Dictionary) -> void:
		hits += 1

func test_swing_plays_once_for_multiple_targets_and_whiff_is_silent() -> void:
	var player := preload("res://actors/player/player.tscn").instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_physics_process(false)
	player.animator = null # Use the authored hitbox, independent of animated foot placement.
	player._feedback.queue_free()
	var recorder := ContactRecorder.new()
	player.add_child(recorder)
	player._feedback = recorder
	var targets: Array[Target] = []
	for x: float in [-0.1, 0.1]:
		var target := Target.new()
		target.collision_layer = 1 << 2
		target.collision_mask = 0
		var collider := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 0.1
		collider.shape = shape
		target.add_child(collider)
		add_child_autofree(target)
		target.position = Vector3(x, 0.8, -0.9)
		targets.append(target)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.facing = Vector3.FORWARD
	assert_true(player.trigger_light_attack())
	var move: TaijutsuMove = player.taijutsu.current_move
	player.taijutsu.advance(move.startup + 0.001)
	player._check_melee_hits()
	player._check_melee_hits()
	assert_eq(targets[0].hits, 1)
	assert_eq(targets[1].hits, 1)
	assert_eq(recorder.sounds.size(), 1)
	if not recorder.sounds.is_empty():
		assert_eq(recorder.sounds[0], move.hit_sound)
	player.taijutsu.cancel_all()
	player.state = PlayerController.State.MOVE
	for target: Target in targets:
		target.position.z = 20.0
	await get_tree().physics_frame
	assert_true(player.trigger_light_attack())
	player.taijutsu.advance(player.taijutsu.current_move.startup + 0.001)
	player._check_melee_hits()
	assert_eq(recorder.sounds.size(), 1, "Whiff adds no sound")

func test_selectable_moves_have_distinct_short_non_looping_hits() -> void:
	var paths: Array[String] = []
	for style_path: String in ShaderLabController.STYLE_PATHS:
		var style: TaijutsuStyle = load(style_path) as TaijutsuStyle
		for move: TaijutsuMove in style.moves:
			var sample := move.hit_sound as AudioStreamWAV
			assert_not_null(sample, move.id)
			if sample == null:
				continue
			assert_false(paths.has(sample.resource_path), "One distinct recording per move")
			paths.append(sample.resource_path)
			assert_between(sample.get_length(), 0.15, 0.4)
			assert_eq(sample.loop_mode, AudioStreamWAV.LOOP_DISABLED)
	assert_eq(paths.size(), 3, "T-127: the Gentle Palm chain is the only selectable style")

func test_recorded_sound_keeps_pitch_and_ignores_visual_budget() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.max_bursts = 0
	add_child_autofree(feedback)
	assert_null(feedback._audio.stream, "No synthesized fallback")
	var sample: AudioStream = preload("res://audio/hits/kick_1a.wav")
	feedback.contact(Vector3.ZERO, Vector3.FORWARD, false, Color.WHITE, sample)
	assert_eq(feedback._audio.stream, sample)
	assert_eq(feedback._audio.pitch_scale, 1.0)
	assert_true(feedback._audio.playing)
	assert_true(feedback._bursts.is_empty())
	feedback.reset()
	assert_false(feedback._audio.playing)
	feedback.contact(Vector3.ZERO, Vector3.FORWARD, true, Color.WHITE, sample)
	assert_eq(feedback._audio.pitch_scale, 1.0)
	feedback.reset()
	feedback.profile.sound_enabled = false
	feedback.contact(Vector3.ZERO, Vector3.FORWARD, false, Color.WHITE, sample)
	assert_false(feedback._audio.playing)

func test_bounded_bursts_private_materials_and_cleanup() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	feedback.profile.max_bursts = 2
	add_child_autofree(feedback)
	var scale_before: float = Engine.time_scale
	for i: int in 5:
		feedback.contact(Vector3.ZERO, Vector3.FORWARD, true, Color.RED)
	assert_eq(feedback._bursts.size(), 2)
	assert_ne(feedback._bursts[0].material_override, feedback._bursts[1].material_override)
	feedback._process(1.0)
	assert_true(feedback._bursts.is_empty())
	assert_eq(Engine.time_scale, scale_before)
	feedback.contact(Vector3.ZERO, Vector3.FORWARD, false, Color.BLUE)
	feedback.reset()
	assert_true(feedback._bursts.is_empty())

func test_disabled_feedback_does_not_allocate() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.enabled = false
	add_child_autofree(feedback)
	feedback.contact(Vector3.ZERO, Vector3.FORWARD, false, Color.WHITE)
	assert_true(feedback._bursts.is_empty())

func test_contact_stays_in_world_space_when_attacker_moves() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	add_child_autofree(feedback)
	var point := Vector3(1, 2, 3)
	feedback.contact(point, Vector3.RIGHT, false, Color.RED)
	feedback.position += Vector3(5, 0, 0)
	assert_eq(feedback._bursts[0].global_position, point)

func test_shake_only_on_contact_and_settles_back_to_baseline() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	add_child_autofree(feedback)
	feedback._process(0.016)
	assert_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO, "No shake without a contact")
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, true, Color.RED)
	feedback._process(0.001)
	assert_ne(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO)
	feedback._process(1.0)
	assert_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO)

func test_ink_splat_gets_its_own_seed_and_hit_direction() -> void:
	var feedback := ImpactFeedback.new()
	feedback.profile = CombatFeedbackProfile.new()
	feedback.profile.sound_enabled = false
	add_child_autofree(feedback)
	feedback.contact(Vector3.ZERO, Vector3.RIGHT * 3.0, false, Color.RED)
	feedback.contact(Vector3.ZERO, Vector3.RIGHT, false, Color.RED)
	var a := feedback._bursts[0].material_override as ShaderMaterial
	var b := feedback._bursts[1].material_override as ShaderMaterial
	assert_ne(a.get_shader_parameter("seed"), b.get_shader_parameter("seed"))
	assert_true((a.get_shader_parameter("hit_direction") as Vector3).is_equal_approx(Vector3.RIGHT))
