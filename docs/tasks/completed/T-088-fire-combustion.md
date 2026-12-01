# T-088: Fire enhancement: Combustion

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-088-fire-combustion`
- **Depends on:** T-085

## Goal

Build Combustion as a finished feature on the enhancement system: rules, visuals, sound and
tuning. Spread Burning across a group and keep it exploding.

## May touch

- `game/core/combat/`: the Combustion behaviour
- `game/data/enhancements/`
- `game/render/vfx/`: explosion effects and the Burning pip look
- `game/audio/`: explosion sounds
- `game/tests/core/`

## Done when

- [x] **Rules** (combat-model §4):
  - Burning on enhancement hits;
  - an explosion on every stack gain: small at 1 and 2, large at 3, then reset;
  - the end-of-frame spread to other Burning enemies, gated to once per 0.5 s, skipping
    enemies that gained that frame;
  - explosions are after-effects.
- [x] **Visuals:**
  - small and large explosions that read at pixel scale in the nature color;
  - Burning pips;
  - a readable tell when a spread fires.
- [x] **Sound:** small and large explosion sounds that stay readable when many fire at once
  (voice limit or variation).
- [x] **Feedback:** hit stop and shake on the large explosion, through `CombatFeedbackProfile`.
  Small explosions stay light.
- [x] **Tuning:** damage, radii, gate and decay are exported and set from an arena playtest
  against a full wave. Record the values in Notes.
- [x] Unit tests for the spread gate, same-frame exclusion and the reset at 3.
- [x] Checked in the Shader Lab and the arena.

## Notes

- **Tuning (`game/data/enhancements/combustion.tres`, `CombustionEnhancementDef`):**
  - `decay_time = 4.0 s`, `spread_gate = 0.5 s`
  - Small explosion (stacks 1 & 2): `small_damage = 7.0`, `small_radius = 1.9 m`, `small_knockback = 1.2` (light, no hit stop / no shake)
  - Large explosion (stack 3 payoff): `large_damage = 24.0`, `large_radius = 3.4 m`, `large_knockback = 4.2`, `large_reaction = STAGGER`, `large_hit_stop = HEAVY`, `large_shake_reaction = KNOCKDOWN` (routed through `CombatFeedbackProfile`)
  - Audio: 3 small + 2 large explosion WAV variations (`game/audio/enhancements/`), `max_audio_voices = 4`, `pitch_jitter = 0.08`, large explosions preempt small voices when all 4 voices are busy.
- **Verification:**
  - `godot --headless --path game --import` clean.
  - Full GUT suite: 342/342 passing (8494 asserts), including `game/tests/core/test_combustion.gd`.
  - Arena wave verification (5 Grunts, 3 strikes spaced past spread gate): 5 small explosions, 2 spreads (3 targets), 1 large payoff explosion. Shader Lab loads cleanly.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
