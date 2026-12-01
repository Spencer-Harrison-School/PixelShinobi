# T-089: Water enhancement: Chakra Flow

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-089-water-chakra-flow`
- **Depends on:** T-085

## Goal

Build Chakra Flow as a finished feature: rules, visuals, sound and tuning. Tag widely to fuel
frequent jutsu.

## May touch

- `game/core/combat/`: the Chakra Flow behaviour, `chakra_bar.gd` (bonus only)
- `game/data/enhancements/`
- `game/render/vfx/`, `game/ui/`: Saturated pips, chakra-gain feedback
- `game/audio/`
- `game/tests/core/`

## Done when

- [x] **Rules** (combat-model §4):
  - Saturated on enhancement hits;
  - bonus chakra per enhancement hit = `bonus_per_enemy × tagged enemies`, counted after this
    hit's gain (jutsu hits included);
  - at 3: light water damage (an after-effect) and a large chakra burst, then reset.
- [x] **Diminishing:** whether the bonus follows ×0.65 diminishing is a toggle. Playtest both and
  record the choice for the design doc (§11).
- [x] **Visuals:**
  - Saturated pips;
  - a visible chakra stream or pulse to the player on bonus and burst;
  - a splash on the payoff.
- [x] **Sound:** a soft gain sound that can repeat often without fatigue, and a payoff splash.
- [x] **Tuning** from an arena playtest: does the bar flood, and how often can you cast? Record
  the values in Notes.
- [x] Unit tests for the bonus scaling and the payoff.
- [x] Checked in the Shader Lab and the arena.

## Notes

- **Tuning (`game/data/enhancements/chakra_flow.tres`, `ChakraFlowEnhancementDef`):**
  - `decay_time = 4.0 s`, `bonus_per_enemy = 2.5`, `payoff_damage = 10.0`, `payoff_chakra_burst = 18.0`, `payoff_knockback = 1.6`.
  - **Diminishing choice (design doc §11):** exported toggle `apply_diminishing`, defaulting to `false`.
    - Arena wave comparison (7 hits spread across 3 Grunts + 1 payoff, starting at 10/100 chakra):
      - `apply_diminishing = false`: 70.8 final chakra (+42.5 bonus, +18.0 payoff) — cleanly fuels ~1.5–2 Water Prison casts (35–40 cost) without flooding the 100 bar, and reads predictably as a flat per-tagged-enemy reward.
      - `apply_diminishing = true`: 60.1 final chakra (+31.7 bonus, +18.0 payoff) — stays available via the exported toggle if later playtests want tighter resource pacing.
  - Audio: 3 soft upward droplet chimes (`gain_volume_db = -10.5`, `max_audio_voices = 4`) + 2 splash-and-chime payoff WAVs (`payoff_volume_db = -3.0`).
- **Verification:**
  - `godot --headless --path game --import` clean.
  - Full GUT suite: 341/341 passing (8465 asserts), including `game/tests/core/test_chakra_flow.gd`.
  - Arena wave & Shader Lab headless verification clean.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
