# T-043: Code-as-DAW 5-stem music pipeline and adaptive Godot audio engine

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-043-adaptive-music-pipeline`
- **Depends on:** T-042

## Goal

Build a reproducible Python Code-as-DAW (`art/audio/music/`) that renders a cohesive 5-track acoustic shinobi soundtrack (taiko, shamisen, shakuhachi, singing bowl, Koshi chimes) plus scale-matched weaving notes—supporting real multi-velocity WAV sample kits with automatic placeholders—and wire it into a data-driven Godot 4.7 adaptive audio system (`AudioStreamSynchronized`, pure `MusicIntensity`, Twin-Weave low-pass *ma* filter, death requiem transition, and `arena_main` integration).

## May touch

- `art/audio/music/` (Code-as-DAW renderer, scores, kit manifest, README)
- `game/audio/music/` (exported runtime `.ogg` stems + `.import` sidecars)
- `game/audio/weave/` (exported runtime scale-matched weaving WAVs + `.import` sidecars)
- `game/core/data/music_track_def.gd`, `.uid` (new)
- `game/core/audio/music_intensity.gd`, `.uid` (new)
- `game/core/audio/adaptive_music_player.gd`, `.uid` (new)
- `game/data/audio/` (new `MusicTrackDef` `.tres` resources: `main_theme`, `exploration_stripped`, `shibuki_combat`, `boss_battle`, `death_requiem`)
- `game/rooms/arena_main.gd`, `game/rooms/arena_main.tscn`
- `game/tests/core/test_music_intensity.gd`, `.uid` (new)
- `game/tests/core/test_adaptive_music.gd`, `.uid` (new)
- `docs/tasks/completed/T-043-adaptive-music-pipeline.md`, `docs/tasks/README.md`

## Done when

- [x] `py art/audio/music/render_score.py` reproducibly renders all 5 cohesive tracks (14 sample-accurate `.ogg` stems) into `game/audio/music/` and 6 scale-matched weaving WAVs into `game/audio/weave/`.
- [x] `art/audio/music/kit_manifest.json` maps 204 real multi-velocity, round-robin acoustic sample zones from `sounds/instruments/` with graceful fallback synths if source files are absent.
- [x] `MusicTrackDef` resources (`main_theme`, `exploration_stripped`, `shibuki_combat`, `boss_battle`, `death_requiem`) drive all tracks and weaving notes as pure data.
- [x] `MusicIntensity` pure logic calculates smooth intensity across encounter waves, melee hits, jutsu casts, infusion, low health, room clear, and Twin-Weave *ma*.
- [x] `AdaptiveMusicPlayer` plays synchronized stems via `AudioStreamSynchronized`, applies a low-pass filter on the `Music` bus during Twin Weave, plays scale-matched weaving notes on the `Weave` bus, and transitions to `death_requiem` on player death.
- [x] `arena_main.tscn` and `arena_main.gd` wire `AdaptiveMusicPlayer` to `PlayerController` and `EncounterDirector` (with `M` mute toggle).
- [x] Headless `--import` generates `.uid` and `.import` files (with looping enabled on looping stems and disabled on `death_requiem`).
- [x] New GUT tests and full GUT test suite pass headless.

## Notes

- 2026-11-28: Built Python Code-as-DAW (`art/audio/music/daw_engine.py`, `kit_manifest.json`, `soundtrack_scores.py`, `hirajoshi_scores.py`, `render_score.py`), Godot `MusicTrackDef`, pure `MusicIntensity`, and `AdaptiveMusicPlayer` wired into `arena_main.tscn`/`arena_main.gd`.
- 2026-11-28: Mapped 204 real acoustic sample zones (`Low Explosive Taiko Drums` Odaiko/Flams/Buzzes/Okedo/Shime/Rimshots/KaHigh/TakeSlap, 3-string `shamisen_short.wav` slices, chromatic `MDM Shakuhachi v1.1` in D, `Tibetan Singing Bowl` Mallet/Drone, `Koshi Water Chimes`, `WIND.wav`, and `Studio.wav`/`Church.wav` IRs).
- 2026-11-28: Added millisecond peak-lead alignment, 18% onset trimming, unified 8th-note pocket, smooth sustained shakuhachi swells, and industry-standard mastering chain (Abbey Road band-passed convolution reverb with 18 ms pre-delay, Mid-Side mono low-end <130 Hz, dynamic 2.4–7.2 kHz de-harsher, warm treble shelf + 12.5 kHz rolloff, analog <550 Hz body warmth, slow-attack bus glue compression, soft limiter).
- 2026-11-28: Promoted Set 2 (`v2` D *Hirajoshi* motif extracted from the source taiko-shamisen track) to default runtime stems per human approval; preserved Set 1 in `soundtrack_scores.py` (`--set v1`). Committed and merged to `main` per human instruction.
