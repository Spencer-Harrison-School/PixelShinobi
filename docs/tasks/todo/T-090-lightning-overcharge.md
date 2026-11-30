# T-090: Lightning enhancement: Overcharge

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-090-lightning-overcharge`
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

- [ ] **Rules** (combat-model §4):
  - Charged on enhancement hits;
  - per Charged enemy: movement speed (**capped**) and attack speed (**not capped**);
  - at 3: lightning damage (an after-effect) and a stun through `EnemyControl`, then reset.
- [ ] **Animation:**
  - attack speed scales the sakuga kicks and palms without breaking contact timing, hit stop or
    input buffering;
  - if needed, add a playback-rate limit under the stat, with a decision note.
- [ ] **Visuals:**
  - Charged pips;
  - a speed tell on the player that grows with the count;
  - a lightning strike and a stunned tell on the payoff.
- [ ] **Sound:** a charge-up tick and a payoff crack.
- [ ] **Tuning:** the speed cap and per-enemy values from an arena playtest. Record the values in
  Notes.
- [ ] Unit tests for the cap, the uncapped attack speed and the stun through `EnemyControl`
  (including elite resistance).
- [ ] Checked in the Shader Lab and the arena.
