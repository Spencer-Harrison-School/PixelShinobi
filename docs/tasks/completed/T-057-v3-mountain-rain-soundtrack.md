# T-057: v3 Tranquil Mountain Rain Drum, Flute & Taiko Soundtrack (Combat Shamisen Escalation)

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-057-v3-mountain-rain-soundtrack`
- **Depends on:** T-043

## Goal

Compose and wire a `v3` tranquil mountain eastern martial-arts soundtrack centered on acoustic steel-tongue **rain drum**, gentle **rainfall**, warm breathy **shakuhachi flute**, and grounded meditative **taiko** with **zero shamisen plucks** in calm/exploration/main-theme/death states, introducing **shamisen** cleanly in combat stems (`Stem 3–4`) when fighting intensifies.

## May touch

- `art/audio/music/daw_engine.py`
- `art/audio/music/kit_manifest.json`
- `art/audio/music/mountain_v3_scores.py` (new)
- `art/audio/music/render_score.py`
- `art/audio/music/exports.json`
- `game/audio/music/` (exported `.ogg` runtime stems)
- `game/data/audio/` (`main_theme.tres`, `exploration_stripped.tres`, `shibuki_combat.tres`, `boss_battle.tres`, `death_requiem.tres`)
- `docs/tasks/todo/T-057-v3-mountain-rain-soundtrack.md`
- `docs/tasks/README.md`

## Done when

- [x] `daw_engine.py` and `kit_manifest.json` add physical-modeled acoustic `rain_drum`, real `rain_bed` (`RAIN_LOOP.wav`), soft breathy `flute_calm` (`4003_Shakuhachi` low-velocity + `MDM Shakuhachi`), and `koshi_soft` (`L1` water chimes).
- [x] `art/audio/music/mountain_v3_scores.py` scores all 5 tracks (`main_theme`, `exploration_stripped`, `shibuki_combat`, `boss_battle`, `death_requiem`) in tranquil D Minor Pentatonic with **zero shamisen** in `main_theme`, `exploration_stripped`, `death_requiem`, and Stems 1–2 of combat/boss, introducing shamisen in Stems 3–4 of combat/boss.
- [x] `render_score.py` supports `--set v3` (default `v3`, preserving `v1` and `v2`) and renders all runtime `.ogg` stems plus stereo preview WAVs into `art/audio/music/previews_v3/` (including calm-only and calm→combat transition previews).
- [x] `game/data/audio/*.tres` BPMs and stem thresholds match `v3`; Godot `--import` and all 183 GUT tests pass.

## Notes

- 2026-11-28 (gemini):
  - Added physical-modeled steel-tongue `rain_drum` (soft felt-mallet attack bloom, sympathetic coupled doublet shimmer, tuned octave + lotus twelfth harmonics, gentle 3.1 kHz silk warmth, circular shell stereo spatialization) and fallback `rain_bed` to `art/audio/music/daw_engine.py`.
  - Mapped real `RAIN_LOOP.wav` (`rain_bed`), low-velocity breathy `4003_Shakuhachi` + `MDM Shakuhachi` (`flute_calm`), and `L1` Koshi Water Chimes (`koshi_soft`) in `art/audio/music/kit_manifest.json`.
  - Composed all 5 `v3` tracks in D Minor Pentatonic / D Yo-Min'yo (`art/audio/music/mountain_v3_scores.py`):
    - `main_theme` (84 BPM, 16 bars, 0 shamisen): rain + rain drum + singing bowl + calm flute + meditative taiko.
    - `exploration_stripped` (86 BPM, 16 bars, 2 stems, 0 shamisen): rain + rain drum + calm taiko + spacious flute *ma*.
    - `shibuki_combat` (94 BPM, 16 bars, 5 adaptive stems): Stem 1 (rain + rain drum + meditative taiko, 0 shamisen) → Stem 2 (mountain flute + focused taiko/shime, 0 shamisen) → Stem 3–4 (introduces Tsugaru shamisen chops & lead in combat) → Stem 5 (O-daiko flams + soaring flute climax).
    - `boss_battle` (102 BPM, 16 bars, 5 adaptive stems): stormy rain drum/flute/taiko base (0 shamisen in Stems 1–2) escalating into fierce shamisen duel (Stems 3–4) and peak climax (Stem 5).
    - `death_requiem` (70 BPM, 8 bars, non-looping, 0 shamisen): rain, single O-daiko toll, singing bowl, falling rain-drum droplets, and solitary grieving flute.
  - Auditioned stereo previews in `art/audio/music/previews_v3/`, balanced `rain_bed`, `flute_calm`, `rain_drum`, and `stem_03_shamisen_chops`, re-rendered, imported cleanly in Godot (`--import`), and verified **183/183 GUT tests passing**.
  - Human approved and merged into `main`.
