extends GutTest

func _enable_vocal_test(voice: CombatVoice) -> void:
	voice.profile = voice.profile.duplicate() as CombatVoiceProfile
	voice.profile.enabled = true

## Automated tests for T-027 ShaderHotReloader and ShaderLabController.


func test_clip_picker_auditions_vocals_on_start_and_repeat_but_not_scrub() -> void:
	var lab: ShaderLabController = create_live_lab()
	_enable_vocal_test(lab._preview_voice)
	watch_signals(lab._preview_voice)
	lab.play_animation_clip(&"gp_opening_palm")
	assert_signal_emit_count(lab._preview_voice, "played", 1)
	lab._anim_player.stop()
	lab._update_animation_and_attack_progress(0.0)
	assert_signal_emit_count(lab._preview_voice, "played", 2, "Repeating a clip chooses another vocal")
	lab.play_animation_clip(&"hit")
	assert_signal_emit_count(lab._preview_voice, "played", 3)
	assert_true(get_signal_parameters(lab._preview_voice, "played")[1], "Hit preview uses hurt bank")
	lab.play_animation_clip(&"idle")
	assert_signal_emit_count(lab._preview_voice, "played", 3)
	lab._is_playing = false
	lab.play_animation_clip(&"gp_piercing_palm")
	lab._scrub_slider.value = 0.5
	lab._update_animation_and_attack_progress(0.0)
	assert_signal_emit_count(lab._preview_voice, "played", 3, "Paused selection and scrubbing stay silent")


func test_live_lab_uses_actor_vocals_without_duplicate_picker_audio() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	preview.reset()
	_enable_vocal_test(preview.player.combat_voice)
	_enable_vocal_test(preview.target.combat_voice)
	watch_signals(lab._preview_voice)
	watch_signals(preview.player.combat_voice)
	watch_signals(preview.target.combat_voice)
	assert_true(preview.request_attack(false))
	assert_signal_emit_count(preview.player.combat_voice, "played", 1)
	preview.damage_player_for_test(1.0)
	assert_signal_emit_count(preview.player.combat_voice, "played", 2)
	preview.target.take_hit(Hit.make(1.0))
	assert_signal_emitted(preview.target.combat_voice, "played")
	assert_signal_not_emitted(lab._preview_voice, "played")


func test_hot_reloader_discovers_lab_shaders_and_reloads_on_file_edit() -> void:
	var reloader := ShaderHotReloader.new()
	add_child_autofree(reloader)

	var found: PackedStringArray = reloader.discover_lab_shaders()
	assert_true(found.has("res://render/shaders/lab/attack_chakra_surge.gdshader"), "Discovers starter body attack shader")
	assert_true(found.has("res://render/shaders/lab/attack_chakra_slash.gdshader"), "Discovers starter slash arc shader")

	# Write a temporary shader in user:// and verify live content hot-reload.
	var tmp_path := "user://t027_hot_reload_test.gdshader"
	var src_v1 := "shader_type spatial;\nuniform float test_gain = 1.0;\nvoid fragment() { ALBEDO = vec3(test_gain); }\n"
	var src_v2 := "shader_type spatial;\nuniform float test_gain = 2.5;\nvoid fragment() { ALBEDO = vec3(test_gain, 0.5, 0.2); }\n"

	var f1 := FileAccess.open(tmp_path, FileAccess.WRITE)
	assert_not_null(f1, "Opens temporary shader for writing")
	f1.store_string(src_v1)
	f1.close()

	var mat := ShaderMaterial.new()
	var sh: Shader = reloader.bind_material(tmp_path, mat)
	assert_not_null(sh, "Creates live Shader object")
	assert_eq(mat.shader, sh, "Binds live shader onto material")
	assert_true(sh.code.contains("test_gain = 1.0"), "Loads initial shader source")

	var reloaded_paths: Array[String] = []
	reloader.shader_reloaded.connect(func(p: String, _s: Shader, _ts: String) -> void: reloaded_paths.append(p))

	var f2 := FileAccess.open(tmp_path, FileAccess.WRITE)
	f2.store_string(src_v2)
	f2.close()

	reloader.check_for_changes()
	assert_eq(reloaded_paths.size(), 1, "Detects edit on disk and emits shader_reloaded")
	assert_true(sh.code.contains("test_gain = 2.5"), "Updates Shader.code live without replacing instance")
	assert_eq(mat.shader, sh, "Bound ShaderMaterial keeps updated Shader")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func test_shader_lab_scene_loads_and_switches_modes_and_animations() -> void:
	var packed: PackedScene = load("res://render/shader_lab.tscn") as PackedScene
	assert_not_null(packed, "shader_lab.tscn loads")
	var inst: Node = packed.instantiate()
	add_child_autofree(inst)

	var lab: ShaderLabController = inst.get_node_or_null("WorldViewport/LabWorld") as ShaderLabController
	assert_not_null(lab, "ShaderLabController resolves inside shader_lab.tscn")
	assert_true(lab.get_viewport().audio_listener_enable_3d, "Lab world must listen to recorded 3D impacts")

	lab.play_animation_clip(&"charged_heavy")
	lab.set_target_mode(ShaderLabController.TargetMode.MODEL_OVERLAY)
	assert_not_null(lab.get_inspected_material(), "Model overlay material active")

	lab.set_target_mode(ShaderLabController.TargetMode.MODEL_REPLACE)
	assert_not_null(lab.get_inspected_material(), "Model replace material active")

	lab.set_target_mode(ShaderLabController.TargetMode.ATTACK_ARC_ONLY)
	assert_not_null(lab.get_inspected_material(), "Attack arc material active")

	lab.set_model_mode(ShaderLabController.ModelMode.GRUNT_DUMMY)
	lab.set_model_mode(ShaderLabController.ModelMode.SHINOBI_MAGE)
	lab.set_target_mode(ShaderLabController.TargetMode.PAIRED_ATTACK)
	assert_not_null(lab.get_inspected_material(), "Paired attack mode active")


func create_live_lab() -> ShaderLabController:
	var scene: Node = preload("res://render/shader_lab.tscn").instantiate()
	add_child_autofree(scene)
	var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
	lab.set_physics_process(false)
	lab._combat_preview.set_physics_process(false)
	lab._combat_preview.input_blocked = false
	return lab

func test_live_lab_lists_the_playable_style_and_every_clip() -> void:
	var lab: ShaderLabController = create_live_lab()
	assert_eq(lab._style_option.item_count, 1)
	assert_false(ShaderLabController.STYLE_PATHS.has("res://data/taijutsu/wind_step.tres"), "T-127: Wind Step is retired")
	for clip: StringName in AnimationCatalog.RETIRED_CLIPS:
		assert_false(lab._anim_buttons.has(clip), "%s is not listed" % clip)
	assert_false(ShaderLabController.STYLE_PATHS.has("res://data/taijutsu/wing_chun.tres"))
	assert_eq(lab._model_mode, ShaderLabController.ModelMode.FLUID_COMBAT)
	assert_true(lab._combat_preview.live_controls)
	assert_true(lab._combat_preview.enabled)
	for index: int in ShaderLabController.STYLE_PATHS.size():
		lab._select_combat_style(index)
		assert_eq(lab._move_option.item_count, lab._combat_preview.style.moves.size() + 1)
		for move: TaijutsuMove in lab._combat_preview.style.moves:
			assert_true(lab._combat_preview.player.animator.has_clip(move.animation))
			assert_true(lab._anim_buttons.has(move.animation))
	# T-068: the ANIMATIONS list is exactly the catalog (base clips, then each style), run included.
	assert_eq(lab._anim_buttons.size(), AnimationCatalog.all_clips().size())
	assert_true(lab._anim_buttons.has(&"run"))
	for clip: StringName in lab._anim_buttons:
		assert_true(AnimationCatalog.all_clips().has(clip), "%s is not in the catalog" % clip)

func test_normal_movement_attacks_and_space_dodge_do_not_pause_lab() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	await get_tree().physics_frame
	await get_tree().physics_frame
	var start: Vector3 = preview.player.global_position
	Input.action_press("move_up")
	for frame: int in 6:
		preview._physics_process(1.0 / 60.0)
		await get_tree().physics_frame
	Input.action_release("move_up")
	assert_lt(preview.player.global_position.z, start.z - 0.1)
	await get_tree().process_frame
	Input.action_press(GameInput.LIGHT)
	preview._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.LIGHT)
	assert_true(preview.player.taijutsu.is_attacking(), "state=%s input=%s blocked=%s enabled=%s playing=%s just=%s" % [preview.player.state, preview.player.enable_player_input, preview.input_blocked, preview.enabled, preview.playing, Input.is_action_just_pressed(GameInput.LIGHT)])
	preview.player.taijutsu.cancel_all()
	preview.player._set_state(PlayerController.State.MOVE)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	lab._unhandled_input(key)
	Input.action_press(GameInput.DASH)
	preview._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.DASH)
	assert_true(lab._is_playing)
	assert_true(preview.player.is_dashing, "state=%s input=%s cooldown=%s just=%s" % [preview.player.state, preview.player.enable_player_input, preview.player._cooldown_remaining, Input.is_action_just_pressed(GameInput.DASH)])

func test_live_cast_key_does_not_orbit_and_uses_real_chakra() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	var rotation_before: float = lab.model_turntable.rotation.y
	var key := InputEventKey.new()
	key.keycode = KEY_Q
	key.pressed = true
	lab._unhandled_input(key)
	assert_eq(lab.model_turntable.rotation.y, rotation_before)
	Input.action_press(GameInput.JUTSU_1)
	preview._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.JUTSU_1)
	assert_eq(preview.player.state, PlayerController.State.CHANNEL)
	assert_almost_eq(preview.player.chakra_bar.current, 65.0, 0.2)

func test_pause_and_scrub_do_not_advance_or_generate_contacts() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	preview.request_attack(false)
	preview.player.infusion.activate(preview.player.nature, InfusionDef.new())
	lab._toggle_play_pause()
	var elapsed: float = preview.player.taijutsu.move_elapsed
	preview._physics_process(1.0)
	assert_eq(preview.player.taijutsu.move_elapsed, elapsed)
	assert_eq(preview.player.infusion.remaining, 8.0)
	preview.scrub(0.4)
	preview.scrub(0.8)
	assert_eq(preview.contact_count, 0)
	assert_eq(preview.player.chakra_bar.current, 100.0)
	lab._toggle_play_pause()
	assert_true(preview.playing)
	assert_false(preview._scrubbed)

func test_shader_targets_and_nature_switch_keep_live_player_materials_valid() -> void:
	var lab: ShaderLabController = create_live_lab()
	var model: Node3D = lab._combat_preview.player.shinobi_model
	lab.set_target_mode(ShaderLabController.TargetMode.MODEL_OVERLAY)
	lab._apply_nature_index(1)
	assert_eq(lab._combat_preview.player.nature.id, &"water")
	lab.set_target_mode(ShaderLabController.TargetMode.MODEL_REPLACE)
	lab.set_target_mode(ShaderLabController.TargetMode.ATTACK_ARC_ONLY)
	for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
		assert_null((mesh as MeshInstance3D).material_override)
	assert_true(lab._shader_files.has("res://render/impact_burst.gdshader"))
	lab.select_shader_path("res://render/impact_burst.gdshader")
	assert_not_null(lab.get_inspected_material().shader)

func test_glb_reload_updates_both_live_actor_libraries_without_clearing_infusion() -> void:
	var lab: ShaderLabController = create_live_lab()
	lab._combat_preview.player.infusion.activate(lab._combat_preview.player.nature, InfusionDef.new())
	lab._select_combat_style(1)
	lab._combat_preview.request_attack(false)
	assert_true(lab.reload_animations_from_glb())
	assert_true(lab._combat_preview.player.animator.has_clip(&"gp_opening_palm"))
	assert_true(lab._combat_preview.target._animator.has_clip(&"light_3"))
	assert_true(lab._combat_preview.player.infusion.is_active())

func test_sidebar_blocks_mouse_actions_but_not_controller_input() -> void:
	var lab: ShaderLabController = create_live_lab()
	lab._combat_preview.input_blocked = true
	Input.action_press(GameInput.LIGHT)
	lab._combat_preview._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.LIGHT)
	assert_false(lab._combat_preview.player.taijutsu.is_attacking())
	lab._using_controller = true
	assert_true(lab._combat_preview.request_attack(false))

func test_selected_clip_inspection_uses_shared_phase_router() -> void:
	var lab: ShaderLabController = create_live_lab()
	lab._select_combat_style(1)
	var move: TaijutsuMove = lab._combat_preview.style.moves[2]
	lab._combat_preview.inspect_move(move)
	assert_false(lab._combat_preview.live_controls)
	assert_eq(lab._combat_preview.player.taijutsu.current_move.id, move.id)
	assert_eq(lab._combat_preview.player.taijutsu.current_move.animation, move.animation)
	lab._combat_preview._physics_process(0.05)
	assert_gt(lab._combat_preview.player.taijutsu.move_elapsed, 0.0)


func test_reset_and_legacy_return_restore_weaving_lock() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	preview.player.start_dash()
	assert_true(preview.player.weave_input.input_locked)
	preview.reset()
	assert_false(preview.player.weave_input.input_locked)
	lab.set_model_mode(ShaderLabController.ModelMode.SHINOBI_MAGE)
	lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	assert_false(preview.player.weave_input.input_locked)

func test_orbit_keeps_actors_world_aligned_and_controls_camera_relative() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	lab._orbit_preview(PI * 0.5)
	assert_true(preview.global_basis.is_equal_approx(Basis.IDENTITY))
	assert_almost_eq(preview.player.control_yaw, PI * 0.5, 0.0001)
	assert_almost_eq((lab.camera_controller as ShaderLabCamera).preview_yaw, PI * 0.5, 0.0001)
	preview.player.aim = Vector3.FORWARD
	preview.request_attack(false)
	assert_true(preview.player.visual.global_basis.z.is_equal_approx(preview.player._strike_aim))

func test_scrub_source_progress_round_trips_contact_and_recovery_markers() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	preview.request_attack(false)
	for progress: float in [0.0, 0.15, 0.35, 0.42, 0.5, 0.75, 1.0]:
		preview.scrub(progress)
		assert_almost_eq(preview.source_progress(), progress, 0.00001)

func test_wire_plus_weave_does_not_slow_actor_or_host_clocks() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	var original_scale: float = Engine.time_scale
	Engine.time_scale = 0.8
	Input.action_press(GameInput.WEAVE_KEY)
	Input.action_press(GameInput.WIRE)
	preview._physics_process(1.0 / 60.0)
	assert_eq(preview.player.state, PlayerController.State.WEAVE)
	assert_almost_eq(Engine.time_scale, 0.8, 0.0001)
	preview.player._cooldown_remaining = 1.0
	preview.target.state = Grunt.State.HIT_STUN
	preview.target._remaining = 1.0
	preview._physics_process(0.1)
	assert_almost_eq(preview.player._cooldown_remaining, 0.9, 0.0001)
	assert_almost_eq(preview.target._remaining, 0.9, 0.0001)
	Input.action_release(GameInput.WEAVE_KEY)
	Input.action_release(GameInput.WIRE)
	preview.reset()
	assert_almost_eq(Engine.time_scale, 0.8, 0.0001)
	Engine.time_scale = original_scale

func test_wall_casts_are_removed_from_physics_on_reset_and_disable() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	assert_true(preview.player.cast_jutsu_slot(0))
	var shape: JutsuShape
	for child: Node in preview.get_children():
		if child is JutsuShape:
			shape = child as JutsuShape
	assert_not_null(shape)
	preview.reset()
	assert_false(shape.is_inside_tree())
	assert_true(preview.player.cast_jutsu_slot(0))
	preview.set_enabled(false)
	for child: Node in preview.get_children():
		assert_false(child is JutsuShape)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(shape))

func test_root_input_bridge_delivers_unhandled_keys_and_aim_device_events() -> void:
	var lab: ShaderLabController = create_live_lab()
	var bridge: ShaderLabInput = lab.render_controller.get_node("LabInputBridge") as ShaderLabInput
	var key := InputEventKey.new()
	key.keycode = KEY_P
	key.pressed = true
	bridge._unhandled_input(key)
	assert_false(lab._is_playing)
	lab._toggle_play_pause()
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_RIGHT_X
	motion.axis_value = 0.8
	bridge._input(motion)
	bridge._unhandled_input(motion)
	assert_true(lab._using_controller)
	assert_eq(lab._combat_preview.player.melee_direction(), lab._combat_preview.player.facing)


func test_game_speed_slider_scales_combat_clock_without_double_consuming_input() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	assert_not_null(lab._game_speed_slider)
	assert_lte(lab._game_speed_slider.min_value, 1.0)
	assert_gte(lab._game_speed_slider.max_value, 1.3)

	var host_scale: float = Engine.time_scale
	lab.set_game_speed(1.25)
	assert_almost_eq(preview.game_speed, 1.25, 0.0001)
	assert_eq(lab._game_speed_value_lbl.text, "1.25x")

	# Pressing LIGHT once at 1.25x (2 substeps) must start one attack and NOT double-buffer a follow-up.
	Input.action_press(GameInput.LIGHT)
	preview._physics_process(1.0 / 60.0)
	Input.action_release(GameInput.LIGHT)
	assert_true(preview.player.taijutsu.is_attacking())
	assert_false(preview.player.taijutsu.has_buffered_input(), "Substepping at >1.0x must poll actions only once per frame")
	assert_almost_eq(preview.player.taijutsu.move_elapsed, (1.0 / 60.0) * 1.25, 0.0002,
		"Combat move clock advances at 1.25x speed")
	assert_almost_eq(Engine.time_scale, host_scale, 0.0001, "Lab game speed keeps host Engine.time_scale untouched")


func test_live_lab_weave_uses_gameplay_audio() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	var music: AdaptiveMusicPlayer = preview.music_player
	assert_true(music.is_music_playing())
	assert_false(music.muted)

	preview.player._on_weave_started(WeaveResult.Mode.SINGLE)
	preview.player.weave_input.sign_added.emit(WeaveInput.Hand.RIGHT, Sign.UP)
	music._process(0.5)
	assert_lt(music.current_cutoff_hz(), 1000.0)
	assert_lt(music._music_player.volume_db, music.track.base_volume_db - 7.0)

	var result := WeaveResult.new()
	result.mode = WeaveResult.Mode.SINGLE
	result.right = preview.player.available_chakra_words()[0].recipe.duplicate()
	preview.player._on_weave_released(result)
	assert_true(preview.player.chakra_word.is_active())
	music._process(0.8)
	assert_gt(music.current_cutoff_hz(), 19000.0)

	lab.set_model_mode(ShaderLabController.ModelMode.SHINOBI_MAGE)
	assert_true(music.muted)


func test_chakra_jutsu_mode_shows_sage_scroll_all_natures_and_cluster_buffs() -> void:
	var lab: ShaderLabController = create_live_lab()
	var preview: ShaderLabCombatPreview = lab._combat_preview
	assert_eq(lab._natures.size(), 5, "Shader lab exposes all 5 chakra natures")
	assert_false(lab._game_hud.visible)

	lab.set_model_mode(ShaderLabController.ModelMode.CHAKRA_JUTSU)
	assert_true(lab._game_hud.visible, "Jutsu mode shows the game HUD")
	assert_true(lab._jutsu_controls.visible)
	assert_true(preview.chakra_showcase_mode)
	assert_eq(preview.cluster_targets.size(), 2)
	for extra: SparringPartner in preview.cluster_targets:
		assert_true(extra.visible)
		assert_true(extra.is_in_group(&"enemies"))

	# Switch to Water (index 1), damage player, recover from hit-stun, weave Water enhancement, and confirm old buff no longer heals.
	lab._apply_nature_index(1)
	assert_eq(preview.player.nature.id, &"water")
	preview.damage_player_for_test(30.0)
	var hp_after_hit: float = preview.player.health
	assert_lt(hp_after_hit, preview.player.max_health)
	preview._physics_process(preview.player.hit_stun_duration + 0.05)
	assert_eq(preview.player.state, PlayerController.State.MOVE)
	assert_true(preview.weave_chakra_word(true))
	assert_false(preview.player.chakra_word.empowered)
	assert_true(preview.player.chakra_word.is_active())
	var summary: Dictionary = preview.trigger_active_word_demo()
	assert_false(summary["triggered"], "Old v0.4 Abyssal Cleave buff is retired in T-084")
	assert_almost_eq(preview.player.health, hp_after_hit, 0.001)

	# Leaving CHAKRA_JUTSU hides the game HUD and cluster targets.
	lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	assert_false(lab._game_hud.visible)
	assert_false(preview.chakra_showcase_mode)
	for extra: SparringPartner in preview.cluster_targets:
		assert_false(extra.visible)


func _find_run_picker(lab: ShaderLabController) -> RunPicker:
	return lab.ui_root.find_children("*", "RunPicker", true, false)[0] as RunPicker


func _stick_left() -> InputEventJoypadMotion:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = -0.9
	return motion


func test_stick_drops_focus_a_mouse_click_left_on_the_run_picker() -> void:
	var lab: ShaderLabController = create_live_lab()
	var bridge: ShaderLabInput = lab.render_controller.get_node("LabInputBridge") as ShaderLabInput
	var picker: RunPicker = _find_run_picker(lab)
	# A mouse click on the nature option leaves it focused, as Godot does for FOCUS_ALL controls.
	picker.nature_option.grab_focus()
	assert_false(picker.pad_selecting)
	assert_true(picker.blocks_gameplay_input())
	bridge._input(_stick_left())
	assert_false(picker.nature_option.has_focus(), "the stick moves the player, not the picker focus")
	assert_false(picker.blocks_gameplay_input())


func test_start_enters_the_run_picker_and_the_stick_keeps_its_focus() -> void:
	var lab: ShaderLabController = create_live_lab()
	var bridge: ShaderLabInput = lab.render_controller.get_node("LabInputBridge") as ShaderLabInput
	var picker: RunPicker = _find_run_picker(lab)
	picker.focus_first()
	assert_true(picker.pad_selecting)
	bridge._input(_stick_left())
	picker._input(_stick_left())
	assert_true(picker.nature_option.has_focus(), "Start puts the pad in the picker on purpose")


func test_mouse_pick_hands_focus_back_to_the_game() -> void:
	var lab: ShaderLabController = create_live_lab()
	var picker: RunPicker = _find_run_picker(lab)
	picker.style_option.grab_focus()
	picker.select_style(0)
	assert_false(picker.style_option.has_focus())


func test_game_view_shows_the_arena_hud_and_hides_the_lab_panels() -> void:
	var lab: ShaderLabController = create_live_lab()
	lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
	assert_true(lab._game_hud.visible)
	assert_true(lab._game_hud._controls_label.text.contains("[F3/Start]"))
	assert_true(lab._game_hud._controls_label.text.contains("[H/View]"))
	assert_true(lab._game_hud._controls_label.text.contains("[R] Reload shaders"))
	assert_false(lab._game_hud._controls_label.text.contains("Respawn"))
	assert_true(lab._combat_preview.enabled)
	assert_true(lab._combat_preview.chakra_showcase_mode, "Game View fights the enemy cluster")
	assert_false(lab._left_panel.visible)
	assert_false(lab._right_panel.visible)
	assert_eq(lab._game_hud.offset_left, 0.0, "the HUD uses the whole window")
	lab.set_ui_visible(true)
	assert_true(lab._left_panel.visible)
	assert_gte(lab._game_hud.offset_left, ShaderLabController.HUD_LEFT_INSET, "the HUD moves clear of the panels")
	lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	assert_false(lab._game_hud.visible)
	assert_true(lab._left_panel.visible)


func test_leaving_game_view_brings_the_panels_back() -> void:
	var lab: ShaderLabController = create_live_lab()
	lab.set_model_mode(ShaderLabController.ModelMode.GAME_VIEW)
	lab.set_model_mode(ShaderLabController.ModelMode.CHAKRA_JUTSU)
	assert_true(lab._left_panel.visible)
	assert_true(lab._game_hud.visible)


func test_word_buttons_apply_each_enhancement_with_its_nature_and_store_power_words() -> void:
	var lab: ShaderLabController = create_live_lab()
	var player: PlayerController = lab._combat_preview.player
	var expected: Dictionary = {
		"res://data/chakra_words/fire_combustion.tres": &"fire",
		"res://data/chakra_words/water_chakra_flow.tres": &"water",
		"res://data/chakra_words/lightning_overcharge.tres": &"lightning",
	}
	for path: String in expected:
		var word: ChakraWordDef = load(path) as ChakraWordDef
		assert_true(lab.apply_lab_word(word), path)
		assert_eq(player.nature.id, expected[path], "the enhancement switches to its nature")
		assert_eq(player.chakra_word.enhancement_word(), word)
	assert_true(lab.apply_lab_word(load("res://data/chakra_words/power_might.tres") as ChakraWordDef))
	assert_true(lab.apply_lab_word(load("res://data/chakra_words/power_reach.tres") as ChakraWordDef))
	assert_eq(player.chakra_word.power_word_count(), 2)
	assert_eq(player.nature.id, &"lightning", "power words keep the nature")
	assert_eq(lab._game_hud.active_chakra_word_name(), "Overcharge", "the game HUD shows the word")


func test_word_panel_has_a_button_per_v05_word() -> void:
	var lab: ShaderLabController = create_live_lab()
	var labels: PackedStringArray = PackedStringArray()
	for b: Node in lab._words_controls.find_children("*", "Button", true, false):
		labels.append((b as Button).text)
	for expected: String in ["Combustion", "Chakra Flow", "Overcharge", "Might", "Reach"]:
		assert_has(labels, expected)
	for label: String in labels:
		assert_false(label.contains("Stone") or label.contains("Gale"), "no stub enhancements: %s" % label)


func test_side_panels_collapse_to_edge_tabs_and_reopen() -> void:
	var lab: ShaderLabController = create_live_lab()
	lab.set_model_mode(ShaderLabController.ModelMode.CHAKRA_JUTSU)
	lab.set_panel_collapsed(true, true)
	assert_false(lab._left_panel.visible)
	assert_true(lab._left_tab.visible, "a tab brings the left panel back")
	assert_eq(lab._game_hud.offset_left, 0.0, "the HUD takes the freed space")
	lab.set_panel_collapsed(false, true)
	assert_false(lab._right_panel.visible)
	assert_true(lab._right_tab.visible)
	assert_eq(lab._game_hud.offset_right, 0.0)
	lab.set_ui_visible(false)
	assert_false(lab._left_tab.visible, "H hides the tabs too")
	lab.set_ui_visible(true)
	lab._left_tab.pressed.emit()
	lab._right_tab.pressed.emit()
	assert_true(lab._left_panel.visible)
	assert_true(lab._right_panel.visible)
	assert_false(lab._left_tab.visible)
	assert_gte(lab._game_hud.offset_left, lab._left_panel.offset_left + lab._left_panel.size.x)
