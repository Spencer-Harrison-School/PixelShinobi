extends GutTest

func _voice() -> CombatVoice:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var voice := CombatVoice.new()
	voice.feedback = CombatFeedbackProfile.new()
	voice.profile = voice.profile.duplicate() as CombatVoiceProfile
	actor.add_child(voice)
	return voice


func test_banks_are_short_non_looping_recordings() -> void:
	var profile := preload("res://data/audio/combat_voice.tres") as CombatVoiceProfile
	assert_eq(profile.attack_samples.size(), 16)
	assert_eq(profile.hurt_samples.size(), 12)
	for sample: AudioStream in profile.attack_samples + profile.hurt_samples:
		assert_between(sample.get_length(), 0.1, 0.7)
		assert_eq((sample as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_DISABLED)


func test_random_banks_never_repeat_and_overlap_is_bounded() -> void:
	var voice: CombatVoice = _voice()
	var selections: Array[AudioStream] = []
	voice.played.connect(func(sample: AudioStream, _hurt: bool) -> void: selections.append(sample))
	for index: int in range(40):
		voice.attack()
		assert_lte(voice._voices.size(), voice.profile.max_voices)
		if index > 0:
			assert_ne(selections[index], selections[index - 1])
	assert_eq(selections.size(), 40)
	selections.clear()
	voice.profile.hurt_cooldown = 0.0
	for index: int in range(30):
		voice.hurt(1.0)
		if index > 0:
			assert_ne(selections[index], selections[index - 1])
	assert_eq(selections.size(), 30)
	assert_eq(voice._voices.size(), 1, "Hurt replaces effort rather than stacking it")


func test_damage_gate_mute_and_hurt_cooldown() -> void:
	var voice: CombatVoice = _voice()
	watch_signals(voice)
	for damage: float in [0.0, -1.0, INF, NAN]:
		voice.hurt(damage)
	assert_signal_not_emitted(voice, "played")
	voice.feedback.sound_enabled = false
	voice.attack()
	voice.hurt(5.0)
	assert_signal_not_emitted(voice, "played")
	voice.feedback.sound_enabled = true
	voice.feedback.sound_volume = 0.0
	voice.attack()
	assert_signal_not_emitted(voice, "played")
	voice.feedback.sound_volume = 0.4
	voice.hurt(1.0)
	voice.hurt(1.0)
	assert_signal_emit_count(voice, "played", 1)


func test_player_attack_and_accepted_hit_only() -> void:
	var player := preload("res://actors/player/player.tscn").instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_physics_process(false)
	watch_signals(player.combat_voice)
	assert_true(player.trigger_light_attack())
	assert_signal_emit_count(player.combat_voice, "played", 1)
	player.take_hit(Hit.make(0.0))
	assert_signal_emit_count(player.combat_voice, "played", 1)
	player.is_dashing = true
	player.take_hit(Hit.make(5.0))
	assert_signal_emit_count(player.combat_voice, "played", 1)
	player.is_dashing = false
	player.take_hit(Hit.make(5.0))
	assert_signal_emit_count(player.combat_voice, "played", 2)


func test_lethal_enemy_vocal_survives_owner() -> void:
	var enemy := preload("res://actors/enemies/grunt.tscn").instantiate() as Grunt
	enemy.definition = preload("res://data/enemies/grunt.tres")
	add_child(enemy)
	enemy.set_physics_process(false)
	enemy.combat_voice.hurt(1.0)
	var emitter: AudioStreamPlayer3D = enemy.combat_voice._voices[0]
	enemy.take_hit(Hit.make(99999.0))
	assert_true(emitter.playing)
	await get_tree().process_frame
	assert_false(is_instance_valid(enemy))
	assert_true(is_instance_valid(emitter))
	emitter.queue_free()


func test_completed_voices_are_safe_on_replay_and_release() -> void:
	var voice: CombatVoice = _voice()
	voice.attack()
	await get_tree().create_timer(0.5).timeout
	voice.release_tail()
	voice.attack()
	await get_tree().create_timer(0.5).timeout
	voice.attack()
	assert_eq(voice._voices.size(), 1)
