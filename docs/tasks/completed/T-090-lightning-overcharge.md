# T-090: Lightning enhancement: Overcharge

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-090-lightning-overcharge`
- **Depends on:** T-085

## Goal

Build Overcharge as a finished feature: rules, visuals, sound and tuning. Keep momentum for
speed, then cash out stuns.

## May touch

- `game/core/combat/`: the Overcharge behaviour
- `game/data/enhancements/`
- `game/actors/player/player_controller.gd`, `player_animator.gd`: speed multipliers and an
  animation playback-rate limit
- `game/render/vfx/`, `game/audio/`
- `game/tests/core/`

## Done when

- [x] **Rules** (combat-model §4):
  - Charged on enhancement hits;
  - per Charged enemy: movement speed (**capped**) and attack speed (**not capped**);
  - at 3: lightning damage (an after-effect) and a stun through `EnemyControl`, then reset.
- [x] **Animation:**
  - attack speed scales the sakuga kicks and palms without breaking contact timing, hit stop or
    input buffering;
  - if needed, add a playback-rate limit under the stat, with a decision note.
- [x] **Visuals:**
  - Charged pips;
  - a speed tell on the player that grows with the count;
  - a lightning strike and a stunned tell on the payoff.
- [x] **Sound:** a charge-up tick and a payoff crack.
- [x] **Tuning:** the speed cap and per-enemy values from an arena playtest. Record the values in
  Notes.
- [x] Unit tests for the cap, the uncapped attack speed and the stun through `EnemyControl`
  (including elite resistance).
- [x] Checked in the Shader Lab and the arena.

## Notes

- **Tuning (`game/data/enhancements/overcharge.tres`, `OverchargeEnhancementDef`):**
  - `decay_time = 4.0 s`
  - Movement speed: `move_speed_per_enemy = 0.08` (+8%/enemy), `move_speed_cap = 1.40` (caps at 5 Charged enemies). `PlayerAnimator.run_rate_range.y` raised from `1.3` to `1.45` so planted feet don't slide at 1.40× speed.
  - Attack speed: `attack_speed_per_enemy = 0.12` (+12%/enemy, **uncapped stat**).
  - Stack-3 payoff: `payoff_damage = 16.0` (after-effect), `payoff_stun_duration = 1.6 s` routed through `EnemyControl` (weak = 1.6 s, elite = 0.8 s + 4 s CC immunity, boss = immune).
  - Audio: 3 charge-up static ticks (`charge_volume_db = -9.0`, `max_audio_voices = 4`) + 2 thunderbolt payoff cracks (`payoff_volume_db = -2.0`).
- **Animation & playback-rate decision note:**
  - Added `PlayerAnimator.max_attack_playback_rate = 2.2` (exported) and `PlayerController.effective_attack_playback_rate()`, sitting beneath the uncapped `attack_speed_multiplier()` stat. At 10+ Charged enemies, the stat continues rising without cap while playback clamps at 2.2× so sakuga kicks and palms remain readable and never skip contact frames.
  - Added optional `buffer_delta` to `TaijutsuRouter.advance(delta, buffer_delta)` so `PlayerController` decays the input buffer on unscaled actor `delta` rather than attack-speed-scaled delta, preserving the full 0.3 s input buffer at high attack speed.
  - Hit stop runs in `time_scale_channel.advance(delta)` before attack-speed scaling, so hit stop still freezes both move and animation cleanly.
- **Verification:**
  - `godot --headless --path game --import` clean.
  - Full GUT suite: 341/341 passing (8473 asserts), including `game/tests/core/test_overcharge.gd`.
  - Arena wave verification (5 Grunts tagged → 1.40× move, 1.60× attack; payoff stuns Grunt via `EnemyControl` and drops count to 4 → 1.32× move, 1.48× attack) and Shader Lab load clean.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
