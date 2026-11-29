extends GutTest

const MAIN_THEME: MusicTrackDef = preload("res://data/audio/main_theme.tres")
const EXPLORATION_TRACK: MusicTrackDef = preload("res://data/audio/exploration_stripped.tres")
const SHIBUKI_TRACK: MusicTrackDef = preload("res://data/audio/shibuki_combat.tres")
const BOSS_TRACK: MusicTrackDef = preload("res://data/audio/boss_battle.tres")
const DEATH_TRACK: MusicTrackDef = preload("res://data/audio/death_requiem.tres")
const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")


func test_all_five_soundtrack_variations_are_valid_and_configured() -> void:
	var expected: Array[Dictionary] = [
		{"track": MAIN_THEME, "stems": 1, "loop": true},
		{"track": EXPLORATION_TRACK, "stems": 2, "loop": true},
		{"track": SHIBUKI_TRACK, "stems": 5, "loop": true},
		{"track": BOSS_TRACK, "stems": 5, "loop": true},
		{"track": DEATH_TRACK, "stems": 1, "loop": false},
	]
	for entry: Dictionary in expected:
		var track: MusicTrackDef = entry["track"] as MusicTrackDef
		assert_not_null(track)
		assert_eq(track.validation_errors(), [], "Track %s has validation errors" % track.id)
		assert_eq(track.stems.size(), entry["stems"], "Stem count mismatch for %s" % track.id)
		assert_eq(track.loop_stems, entry["loop"], "Loop flag mismatch for %s" % track.id)
		var sync: AudioStreamSynchronized = track.build_synchronized_stream()
		assert_eq(sync.stream_count, entry["stems"])

	for sign_dir: int in [Sign.UP, Sign.RIGHT, Sign.DOWN, Sign.LEFT]:
		assert_not_null(SHIBUKI_TRACK.sound_for_sign(sign_dir), "Missing weave note for sign %d" % sign_dir)
	assert_not_null(SHIBUKI_TRACK.weave_match_sound)
	assert_not_null(SHIBUKI_TRACK.weave_fizzle_sound)


func test_player_death_switches_to_non_looping_death_requiem() -> void:
	var music := AdaptiveMusicPlayer.new()
	music.track = SHIBUKI_TRACK
	music.death_track = DEATH_TRACK
	music.auto_play = false
	add_child_autofree(music)

	var player: PlayerController = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	music.bind_player(player)

	player.take_hit(Hit.make(999.0))
	assert_eq(music.track, DEATH_TRACK)
	assert_gt(music.stem_volume_db(0), -6.0)


func test_adaptive_music_player_drives_stems_twin_weave_filter_and_weave_notes() -> void:
	var music := AdaptiveMusicPlayer.new()
	music.track = SHIBUKI_TRACK
	music.auto_play = false
	add_child_autofree(music)

	var player: PlayerController = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	music.bind_player(player)

	# Calm state: stem 0 audible, upper stems silent.
	music._process(0.1)
	assert_gt(music.stem_volume_db(0), -10.0)
	assert_almost_eq(music.stem_volume_db(4), SHIBUKI_TRACK.silent_db, 0.01)
	assert_gt(music.current_cutoff_hz(), 10000.0)

	# Active high-intensity combat brings in upper stems.
	music.intensity.set_encounter(true, 2, 10)
	music.intensity.set_infusion_active(true)
	music.intensity.on_hit(true)
	music.intensity.on_cast()
	music._process(1.0)
	assert_gt(music.stem_volume_db(1), -12.0)
	assert_gt(music.stem_volume_db(2), -12.0)
	assert_gt(music.stem_volume_db(3), -12.0)
	assert_gt(music.stem_volume_db(4), SHIBUKI_TRACK.silent_db)

	# Entering Twin Weave sweeps the low-pass ma filter downward and ducks mid stems.
	var mid_before: float = music.stem_volume_db(2)
	player._on_weave_started(WeaveResult.Mode.TWIN)
	for _i: int in 15:
		music._process(0.05)
	assert_lt(music.current_cutoff_hz(), 2000.0)
	assert_lt(music.stem_volume_db(2), mid_before - 6.0)
	player._on_weave_cancelled()

	# Scale-matched weave sign playback works on the Weave bus.
	assert_true(music.play_sign_note(Sign.UP))
	assert_true(music.play_weave_match())
	assert_true(music.play_weave_fizzle())

	# Muting silences playback and blocks sign triggers cleanly.
	assert_true(music.toggle_muted())
	assert_false(music.play_sign_note(Sign.RIGHT))
	assert_false(music.toggle_muted())
