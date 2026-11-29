class_name MusicTrackDef
extends Resource
## Data-driven definition for an adaptive multi-stem music track and optional
## hand-sign weaving audio.

@export var id: StringName = &""
@export var display_name: String = ""
@export var bpm: float = 108.0
@export var loop_stems: bool = true

@export_group("Adaptive Stems")
## Ordered from calmest foundation (index 0) to peak climax (last index).
@export var stems: Array[AudioStream] = []
## Intensity [0..1] at which each stem begins fading in.
@export var stem_thresholds: Array[float] = [0.0, 0.22, 0.44, 0.68, 0.86]
## Intensity [0..1] at which each stem reaches full volume.
@export var stem_full_at: Array[float] = [0.05, 0.38, 0.62, 0.84, 0.98]
## Per-stem relative gain trim in dB.
@export var stem_gain_db: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
## Master trim for this track so combat SFX (T-042 hits) stay clear in the mix.
@export var base_volume_db: float = -8.0
## Minimum volume in dB applied when a stem is faded out (effectively silent).
@export var silent_db: float = -60.0

@export_group("Weave Music Mix")
@export var normal_cutoff_hz: float = 20000.0
@export_range(20.0, 20000.0) var weave_cutoff_hz: float = 850.0
@export_range(-24.0, 0.0) var weave_music_trim_db: float = -8.0
@export var twin_weave_cutoff_hz: float = 650.0
@export var filter_lerp_speed: float = 8.0

@export_group("Weave Cues")
@export var sign_up_sound: AudioStream
@export var sign_right_sound: AudioStream
@export var sign_down_sound: AudioStream
@export var sign_left_sound: AudioStream
@export var weave_match_sound: AudioStream
@export var weave_fizzle_sound: AudioStream
@export var weave_volume_db: float = -4.0


func build_synchronized_stream() -> AudioStreamSynchronized:
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = stems.size()
	for i: int in stems.size():
		var stem: AudioStream = stems[i]
		if stem is AudioStreamOggVorbis:
			(stem as AudioStreamOggVorbis).loop = loop_stems
		elif stem is AudioStreamWAV:
			(stem as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if loop_stems else AudioStreamWAV.LOOP_DISABLED
		sync.set_sync_stream(i, stem)
		sync.set_sync_stream_volume(i, silent_db if i > 0 else stem_trim_db(i))
	return sync


func stem_threshold(index: int) -> float:
	if index >= 0 and index < stem_thresholds.size():
		return clampf(stem_thresholds[index], 0.0, 1.0)
	return 0.0


func stem_full(index: int) -> float:
	if index >= 0 and index < stem_full_at.size():
		return clampf(stem_full_at[index], stem_threshold(index), 1.0)
	return maxf(stem_threshold(index), 1.0)


func stem_trim_db(index: int) -> float:
	if index >= 0 and index < stem_gain_db.size():
		return stem_gain_db[index]
	return 0.0


func sound_for_sign(sign_dir: int) -> AudioStream:
	match sign_dir:
		Sign.UP:
			return sign_up_sound
		Sign.RIGHT:
			return sign_right_sound
		Sign.DOWN:
			return sign_down_sound
		Sign.LEFT:
			return sign_left_sound
	return null


func validation_errors() -> Array[String]:
	var errors: Array[String] = []
	if id == &"":
		errors.append("MusicTrackDef.id must not be empty")
	if bpm <= 0.0 or not is_finite(bpm):
		errors.append("MusicTrackDef.bpm must be positive")
	if stems.is_empty():
		errors.append("MusicTrackDef.stems must contain at least one stream")
	for i: int in stems.size():
		if stems[i] == null:
			errors.append("MusicTrackDef.stems[%d] is null" % i)
	return errors
