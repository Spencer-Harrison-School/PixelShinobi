class_name AdaptiveMusicPlayer
extends Node
## Plays a MusicTrackDef's synchronized stems via AudioStreamSynchronized,
## maps live PlayerController and EncounterDirector signals through MusicIntensity,
## sweeps a low-pass ma filter during Twin Weave, and plays scale-matched weaving notes.

const MUSIC_BUS: StringName = &"Music"
const WEAVE_BUS: StringName = &"Weave"

@export var track: MusicTrackDef
@export var death_track: MusicTrackDef
@export var auto_play: bool = true
@export var muted: bool = false

var intensity: MusicIntensity = MusicIntensity.new()

var _music_player: AudioStreamPlayer
var _weave_player: AudioStreamPlayer
var _sync_stream: AudioStreamSynchronized
var _lowpass: AudioEffectLowPassFilter
var _current_cutoff_hz: float = 20000.0
var _bound_player: PlayerController
var _bound_encounter: EncounterDirector
var _last_stem_volumes_db: Array[float] = []
var _playing_death_track: bool = false


func _ready() -> void:
	_ensure_audio_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicStreamPlayer"
	_music_player.bus = MUSIC_BUS
	add_child(_music_player)

	_weave_player = AudioStreamPlayer.new()
	_weave_player.name = "WeaveStreamPlayer"
	_weave_player.bus = WEAVE_BUS
	_weave_player.max_polyphony = 6
	add_child(_weave_player)

	if track != null:
		set_track(track, auto_play)


func _process(delta: float) -> void:
	if track == null or _sync_stream == null:
		return
	if _bound_encounter != null and _bound_encounter.running:
		intensity.set_encounter(true, maxi(0, _bound_encounter.wave_index), _bound_encounter.living_count())
	intensity.advance(delta)
	_apply_stem_mix()
	_update_lowpass(delta)


func set_track(new_track: MusicTrackDef, start_playing: bool = true) -> void:
	_playing_death_track = (new_track != null and new_track == death_track)
	track = new_track
	if _music_player == null:
		return
	if track == null or not track.validation_errors().is_empty():
		_music_player.stop()
		_sync_stream = null
		_last_stem_volumes_db.clear()
		return
	_sync_stream = track.build_synchronized_stream()
	_music_player.stream = _sync_stream
	_music_player.volume_db = track.silent_db if muted else track.base_volume_db
	_weave_player.volume_db = track.silent_db if muted else track.weave_volume_db
	_current_cutoff_hz = track.normal_cutoff_hz
	if _lowpass != null:
		_lowpass.cutoff_hz = _current_cutoff_hz
	_last_stem_volumes_db.resize(track.stems.size())
	_apply_stem_mix()
	if start_playing:
		_music_player.play()


func set_muted(value: bool) -> void:
	muted = value
	if track == null:
		return
	if _music_player != null:
		_music_player.volume_db = track.silent_db if muted else track.base_volume_db
	if _weave_player != null:
		_weave_player.volume_db = track.silent_db if muted else track.weave_volume_db


func toggle_muted() -> bool:
	set_muted(not muted)
	return muted


func bind_player(player: PlayerController) -> void:
	if _bound_player == player:
		return
	_unbind_player()
	_bound_player = player
	if player == null:
		return
	player.move_hit.connect(_on_player_move_hit)
	player.jutsu_cast_succeeded.connect(_on_player_jutsu_cast)
	player.jutsu_fizzled.connect(_on_player_jutsu_fizzled)
	player.prepared_changed.connect(_on_player_prepared_changed)
	player.infusion_changed.connect(_on_player_infusion_changed)
	player.health_changed.connect(_on_player_health_changed)
	player.state_changed.connect(_on_player_state_changed)
	player.died.connect(_on_player_died)
	if player.weave_input != null:
		player.weave_input.sign_added.connect(_on_weave_sign_added)
	intensity.set_health_ratio(player.health / maxf(player.max_health, 1.0))
	intensity.set_infusion_active(player.infusion.is_active())
	intensity.set_twin_weaving(player.state == PlayerController.State.TWIN_WEAVE)
	intensity.set_dead(player.state == PlayerController.State.DEAD)


func bind_encounter(encounter: EncounterDirector) -> void:
	if _bound_encounter == encounter:
		return
	_unbind_encounter()
	_bound_encounter = encounter
	if encounter == null:
		return
	encounter.wave_started.connect(_on_wave_started)
	encounter.room_cleared.connect(_on_room_cleared)
	if encounter.running:
		intensity.set_encounter(true, maxi(0, encounter.wave_index), encounter.living_count())


func play_sign_note(sign_dir: int) -> bool:
	if track == null or _weave_player == null or muted:
		return false
	var stream: AudioStream = track.sound_for_sign(sign_dir)
	if stream == null:
		return false
	_weave_player.stream = stream
	_weave_player.play()
	return true


func play_weave_match() -> bool:
	if track == null or _weave_player == null or muted or track.weave_match_sound == null:
		return false
	_weave_player.stream = track.weave_match_sound
	_weave_player.play()
	return true


func play_weave_fizzle() -> bool:
	if track == null or _weave_player == null or muted or track.weave_fizzle_sound == null:
		return false
	_weave_player.stream = track.weave_fizzle_sound
	_weave_player.play()
	return true


func stem_volume_db(index: int) -> float:
	if index >= 0 and index < _last_stem_volumes_db.size():
		return _last_stem_volumes_db[index]
	return track.silent_db if track != null else -60.0


func current_cutoff_hz() -> float:
	return _current_cutoff_hz


func is_music_playing() -> bool:
	return _music_player != null and _music_player.playing


func _apply_stem_mix() -> void:
	if track == null or _sync_stream == null:
		return
	for i: int in track.stems.size():
		var linear: float = 1.0 if (_playing_death_track and i == 0) else intensity.stem_linear_gain(i, track.stem_threshold(i), track.stem_full(i))
		var db: float = track.silent_db
		if linear > 0.0005:
			db = maxf(track.silent_db, linear_to_db(linear) + track.stem_trim_db(i))
		_sync_stream.set_sync_stream_volume(i, db)
		if i < _last_stem_volumes_db.size():
			_last_stem_volumes_db[i] = db


func _update_lowpass(delta: float) -> void:
	if track == null or _lowpass == null:
		return
	var target_hz: float = track.twin_weave_cutoff_hz if intensity.twin_weaving else track.normal_cutoff_hz
	var t: float = clampf(delta * track.filter_lerp_speed, 0.0, 1.0)
	_current_cutoff_hz = lerpf(_current_cutoff_hz, target_hz, t)
	_lowpass.cutoff_hz = _current_cutoff_hz


func _ensure_audio_buses() -> void:
	var music_idx: int = AudioServer.get_bus_index(MUSIC_BUS)
	if music_idx == -1:
		music_idx = AudioServer.bus_count
		AudioServer.add_bus(music_idx)
		AudioServer.set_bus_name(music_idx, MUSIC_BUS)
		AudioServer.set_bus_send(music_idx, &"Master")

	_lowpass = null
	for fx_idx: int in AudioServer.get_bus_effect_count(music_idx):
		var fx: AudioEffect = AudioServer.get_bus_effect(music_idx, fx_idx)
		if fx is AudioEffectLowPassFilter:
			_lowpass = fx as AudioEffectLowPassFilter
			break
	if _lowpass == null:
		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.cutoff_hz = 20000.0
		_lowpass.resonance = 0.5
		AudioServer.add_bus_effect(music_idx, _lowpass)

	if AudioServer.get_bus_index(WEAVE_BUS) == -1:
		var weave_idx: int = AudioServer.bus_count
		AudioServer.add_bus(weave_idx)
		AudioServer.set_bus_name(weave_idx, WEAVE_BUS)
		AudioServer.set_bus_send(weave_idx, &"Master")


func _unbind_player() -> void:
	if not is_instance_valid(_bound_player):
		_bound_player = null
		return
	if _bound_player.move_hit.is_connected(_on_player_move_hit):
		_bound_player.move_hit.disconnect(_on_player_move_hit)
	if _bound_player.jutsu_cast_succeeded.is_connected(_on_player_jutsu_cast):
		_bound_player.jutsu_cast_succeeded.disconnect(_on_player_jutsu_cast)
	if _bound_player.jutsu_fizzled.is_connected(_on_player_jutsu_fizzled):
		_bound_player.jutsu_fizzled.disconnect(_on_player_jutsu_fizzled)
	if _bound_player.prepared_changed.is_connected(_on_player_prepared_changed):
		_bound_player.prepared_changed.disconnect(_on_player_prepared_changed)
	if _bound_player.infusion_changed.is_connected(_on_player_infusion_changed):
		_bound_player.infusion_changed.disconnect(_on_player_infusion_changed)
	if _bound_player.health_changed.is_connected(_on_player_health_changed):
		_bound_player.health_changed.disconnect(_on_player_health_changed)
	if _bound_player.state_changed.is_connected(_on_player_state_changed):
		_bound_player.state_changed.disconnect(_on_player_state_changed)
	if _bound_player.died.is_connected(_on_player_died):
		_bound_player.died.disconnect(_on_player_died)
	if _bound_player.weave_input != null and _bound_player.weave_input.sign_added.is_connected(_on_weave_sign_added):
		_bound_player.weave_input.sign_added.disconnect(_on_weave_sign_added)
	_bound_player = null


func _unbind_encounter() -> void:
	if not is_instance_valid(_bound_encounter):
		_bound_encounter = null
		return
	if _bound_encounter.wave_started.is_connected(_on_wave_started):
		_bound_encounter.wave_started.disconnect(_on_wave_started)
	if _bound_encounter.room_cleared.is_connected(_on_room_cleared):
		_bound_encounter.room_cleared.disconnect(_on_room_cleared)
	_bound_encounter = null


func _on_wave_started(wave_index: int, count: int) -> void:
	intensity.set_encounter(true, wave_index, count)


func _on_room_cleared() -> void:
	intensity.on_room_cleared()


func _on_player_move_hit(move: TaijutsuMove, _target: Node3D, _gain: float) -> void:
	var heavy: bool = move != null and move.input == TaijutsuStyle.ComboInput.HEAVY
	intensity.on_hit(heavy)


func _on_player_jutsu_cast(_jutsu: JutsuDef, _cast: JutsuCast) -> void:
	intensity.on_cast()


func _on_player_jutsu_fizzled(_weave: WeaveResult, _reason: StringName) -> void:
	play_weave_fizzle()


func _on_player_prepared_changed(jutsu: JutsuDef) -> void:
	if jutsu != null:
		play_weave_match()


func _on_player_infusion_changed(remaining: float) -> void:
	intensity.set_infusion_active(remaining > 0.0)


func _on_player_health_changed(current: float, maximum: float) -> void:
	intensity.set_health_ratio(current / maxf(maximum, 1.0))


func _on_player_state_changed(new_state: PlayerController.State, _prev: PlayerController.State) -> void:
	intensity.set_twin_weaving(new_state == PlayerController.State.TWIN_WEAVE)
	intensity.set_dead(new_state == PlayerController.State.DEAD)


func _on_player_died() -> void:
	intensity.set_dead(true)
	if death_track != null and not _playing_death_track:
		set_track(death_track, true)


func _on_weave_sign_added(_hand: int, sign_dir: int) -> void:
	play_sign_note(sign_dir)
