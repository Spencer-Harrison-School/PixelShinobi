class_name CombatVoice
extends Node
## Presentation only. A dying actor releases its final vocal to finish beside it.
signal played(sample: AudioStream, hurt: bool)

@export var profile: CombatVoiceProfile = preload("res://data/audio/combat_voice.tres")
var feedback: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
var _last_attack: int = -1
var _last_hurt: int = -1
var _hurt_until: int = 0
var _voices: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()


func attack() -> void:
	_play(false)


func hurt(damage: float) -> void:
	if not is_finite(damage) or damage <= 0.0:
		return
	if Time.get_ticks_msec() < _hurt_until:
		return
	if _play(true):
		_hurt_until = Time.get_ticks_msec() + int(profile.hurt_cooldown * 1000.0)


func _play(is_hurt: bool) -> bool:
	var actor := get_parent() as Node3D
	if actor == null or not is_inside_tree() or profile == null or not profile.enabled:
		return false
	if feedback != null and (not feedback.sound_enabled or feedback.sound_volume <= 0.0):
		return false
	var samples: Array[AudioStream] = profile.hurt_samples if is_hurt else profile.attack_samples
	if samples.is_empty():
		return false
	for index: int in range(_voices.size() - 1, -1, -1):
		if not is_instance_valid(_voices[index]) or _voices[index].is_queued_for_deletion():
			_voices.remove_at(index)
	# Hurt interrupts effort; no bank can grow beyond the actor's voice budget.
	if is_hurt:
		for voice: AudioStreamPlayer3D in _voices:
			voice.stop()
			voice.queue_free()
		_voices.clear()
	if _voices.size() >= maxi(1, profile.max_voices):
		var oldest: AudioStreamPlayer3D = _voices.pop_front()
		oldest.stop()
		oldest.queue_free()
	var previous: int = _last_hurt if is_hurt else _last_attack
	var choice: int = _rng.randi_range(0, samples.size() - 2) if samples.size() > 1 and previous >= 0 else _rng.randi_range(0, samples.size() - 1)
	if samples.size() > 1 and previous >= 0 and choice >= previous:
		choice += 1
	if samples[choice] == null:
		return false
	if is_hurt:
		_last_hurt = choice
	else:
		_last_attack = choice
	var emitter := AudioStreamPlayer3D.new()
	emitter.name = "CombatVocal"
	emitter.stream = samples[choice]
	emitter.max_distance = profile.max_distance
	emitter.unit_size = profile.unit_size
	emitter.volume_db = (profile.hurt_volume_db if is_hurt else profile.attack_volume_db) + linear_to_db(feedback.sound_volume if feedback != null else 1.0)
	actor.add_child(emitter)
	emitter.global_position = actor.global_position
	emitter.finished.connect(emitter.queue_free)
	_voices.append(emitter)
	emitter.play()
	played.emit(samples[choice], is_hurt)
	return true


func release_tail() -> void:
	var actor := get_parent() as Node3D
	for index: int in _voices.size():
		if not is_instance_valid(_voices[index]):
			continue
		var voice: AudioStreamPlayer3D = _voices[index]
		if voice.playing and not voice.is_queued_for_deletion():
			voice.reparent(actor.get_parent())
	_voices.clear()
