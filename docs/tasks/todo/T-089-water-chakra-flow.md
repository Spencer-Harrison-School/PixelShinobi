# T-089: Water enhancement: Chakra Flow

- **Owner:** gemini
- **Status:** todo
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

- [ ] **Rules** (combat-model §4):
  - Saturated on enhancement hits;
  - bonus chakra per enhancement hit = `bonus_per_enemy × tagged enemies`, counted after this
    hit's gain (jutsu hits included);
  - at 3: light water damage (an after-effect) and a large chakra burst, then reset.
- [ ] **Diminishing:** whether the bonus follows ×0.65 diminishing is a toggle. Playtest both and
  record the choice for the design doc (§11).
- [ ] **Visuals:**
  - Saturated pips;
  - a visible chakra stream or pulse to the player on bonus and burst;
  - a splash on the payoff.
- [ ] **Sound:** a soft gain sound that can repeat often without fatigue, and a payoff splash.
- [ ] **Tuning** from an arena playtest: does the bar flood, and how often can you cast? Record
  the values in Notes.
- [ ] Unit tests for the bonus scaling and the payoff.
- [ ] Checked in the Shader Lab and the arena.
