# T-085: Nature enhancements: Combustion, Chakra Flow and Overcharge

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-085-nature-enhancements`
- **Depends on:** T-081, T-084

## Goal

Make the three enhancements work on T-081's stack component. While an enhancement is active,
hits tag enemies, and each nature pays off in its own way.

## May touch

- `game/core/combat/`: enhancement rules
- `game/core/data/`: an enhancement def resource
- `game/data/chakra_words/` or a new `game/data/enhancements/`
- `game/actors/player/player_controller.gd`: Overcharge speed only
- `game/core/combat/chakra_bar.gd`: Chakra Flow's bonus only
- `game/tests/core/`

## Done when

- [ ] While the enhancement is active, every non-after-effect hit adds +1 of the nature's
  stack. Nothing is added once it ends.
- [ ] **Fire: Combustion (Burning)**
  - every stack gain triggers an explosion on that enemy: small at 1 and 2, large at 3;
  - stacks are used up at 3;
  - **spread:** any hit gives every *other* Burning enemy +1, gated to once per 0.5 s;
  - explosions are after-effects.
- [ ] **Water: Chakra Flow (Saturated)**
  - every hit grants bonus chakra scaled by the number of Saturated enemies;
  - at 3, light water damage and a large chakra burst, then stacks are used up.
- [ ] **Lightning: Overcharge (Charged)**
  - each Charged enemy adds movement speed (**capped**) and attack speed (**not capped**);
  - at 3, lightning damage and a stun (through T-081's state component), then stacks are used
    up.
- [ ] **Tuning and tests:**
  - every number is an exported resource field;
  - unit tests cover the spread gate, the hit enemy getting only its own +1, the Chakra Flow
    scaling and the speed cap.
- [ ] Placeholder VFX are fine (reuse existing nature-verb effects).
- [ ] Checked in the arena against a wave, for each nature.

## Notes

- Record observations for the playtest: how often Fire's spread fires, whether Chakra Flow
  floods the bar, and how uncapped attack speed looks on the sakuga kicks.
- How Chakra Flow combines with the ×0.65 diminishing is open (design §11). Make it a toggle
  so it can be tested both ways.
