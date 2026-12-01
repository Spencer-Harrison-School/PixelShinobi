# T-088: Fire enhancement: Combustion

- **Owner:** gemini
- **Status:** todo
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

- [ ] **Rules** (combat-model §4):
  - Burning on enhancement hits;
  - an explosion on every stack gain: small at 1 and 2, large at 3, then reset;
  - the end-of-frame spread to other Burning enemies, gated to once per 0.5 s, skipping
    enemies that gained that frame;
  - explosions are after-effects.
- [ ] **Visuals:**
  - small and large explosions that read at pixel scale in the nature color;
  - Burning pips;
  - a readable tell when a spread fires.
- [ ] **Sound:** small and large explosion sounds that stay readable when many fire at once
  (voice limit or variation).
- [ ] **Feedback:** hit stop and shake on the large explosion, through `CombatFeedbackProfile`.
  Small explosions stay light.
- [ ] **Tuning:** damage, radii, gate and decay are exported and set from an arena playtest
  against a full wave. Record the values in Notes.
- [ ] Unit tests for the spread gate, same-frame exclusion and the reset at 3.
- [ ] Checked in the Shader Lab and the arena.
