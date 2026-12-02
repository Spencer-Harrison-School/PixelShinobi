# T-115: Randomized combat vocals and eased attack momentum

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-115-combat-vocals`
- **Depends on:** none

## Goal

Split new recordings into clean individual samples. Randomize player attack and player/enemy hurt vocals in the Shader Lab and arena, preserving impact sounds.

Also preserve incoming planar momentum as an eased, collision-aware slide during attacks, independent of committed strike aim and authored lunges.

## May touch

- `art/audio/process_combat_vocals.py`, `art/audio/combat_vocals.json`, `art/audio/README.md`
- `game/audio/combat/`
- `game/core/audio/combat_voice.gd`, `game/core/audio/combat_voice.gd.uid`
- `game/core/audio/combat_voice_profile.gd`, `game/core/audio/combat_voice_profile.gd.uid`
- `game/data/audio/combat_voice.tres`
- `game/actors/player/player_controller.gd`
- `game/actors/enemies/grunt.gd`, `game/actors/enemies/training_dummy.gd`
- `game/tests/actors/test_attack_momentum.gd`, `game/tests/actors/test_attack_momentum.gd.uid`
- `game/tests/audio/test_combat_voice.gd`, `game/tests/audio/test_combat_voice.gd.uid`
- `art/audio/check_combat_vocals.gd`, `art/audio/check_combat_vocals.gd.uid`
- `docs/tasks/todo/T-115-combat-vocals.md`, `docs/tasks/in-progress/T-115-combat-vocals.md`, `docs/tasks/completed/T-115-combat-vocals.md`, `docs/tasks/README.md`

## Done when

- [x] Reproducible trims and cleanup with safe WAV levels; originals preserved.
- [x] Varied player attack and player/enemy hurt vocals, bounded overlap and no immediate repeats.
- [x] Existing impacts and sound settings work; invulnerable, dead and zero-damage hits are silent.
- [x] Import, appropriate GUT checks and checks loading existing Shader Lab and arena pass.
- [x] Independent review before human merge; record results here.

- [x] Attacks retain movement direction with eased slide; chains do not amplify lunge velocity, stationary attacks stay stationary, defence cancels promptly.

## Notes

- 2026-12-02: Human authorized creation and implementation. Separate worktree alongside T-114. No merge authorized.
- Human follow-up added incoming movement retention during attacks to this ticket.
- Exported 16 attack / 12 hurt samples (0.195-0.365 s, 48 kHz mono), gentle denoise and endpoint fades, -20 dBFS RMS target with -3 dBFS peak ceiling. Source files remain untouched; reproducible script and manifest in art/audio.
- CombatVoice owns per-actor non-repeating random picks, at most two voices, 0.22 s hurt gate, and final enemy vocal release on death. Player attack/tool/jutsu starts and accepted player/enemy damage drive presentation; existing per-move impacts stay.
- Attack momentum captures incoming planar velocity before target lock, eases quadratically over 0.30 s, and adds collision-aware movement independently of strike aim. Buffered chains retain the decaying original rather than amplifying lunge speed. Stationary/reset previews clear old momentum; dash takes over immediately.
- Godot 4.7.2 import passed, including generated class/test UID files. Both existing scenes passed automated attack-slide and player/enemy vocal integration checks (zero failures). Headless verification does not replace subjective listening/playtesting.
- Independent review by review_t115 approved after fixing the stale Shader Lab reset momentum case. Regression checks cover reset, natural audio completion, replay/release, wall collision, attack direction, chained momentum, damage gates and death tails.
- Final full GUT: 555/555 tests passed. Engine output still includes unrelated headless material cleanup warnings and StormRushShape freed-object errors in its existing tests; no changes made outside this ticket. `git diff --check` passed. Status remains review for human playtest and merge.
- 2026-12-02: Human explicitly authorized merging T-115 into main. Independent review approved; ticket closed for the authorized merge.
