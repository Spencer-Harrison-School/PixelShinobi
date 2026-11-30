# T-093: Lightning jutsu: Storm Rush

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-093-storm-rush`
- **Depends on:** T-086

## Goal

Build Storm Rush as a finished jutsu, from gameplay through animation, visuals, sound and
tuning.

## May touch

- `game/jutsu/shapes/`: the Storm Rush shape
- `game/data/jutsu/`
- `game/actors/player/player_animator.gd`
- `art/characters/ronin_shinobi/`: rush animation source
- `game/render/vfx/`, `game/audio/`
- `game/tests/`

## Done when

- [ ] **Gameplay:**
  - uses the rush state (T-086): invulnerable, uncancellable, needs a target in range;
  - zips through up to about 6 enemies (exported), choosing the next target by a clear rule;
  - low-damage jutsu hits on contact;
  - each enemy's aftershock is an after-effect that stuns for 3 s through `EnemyControl`;
  - it ends where the last enemy was;
  - Might scales damage, and Reach scales jump range.
- [ ] **Animation:** hand-authored strike poses held for one or two frames per contact, so it
  reads as a sequence of strikes, not a blur.
- [ ] **Visuals:** lightning trails between targets, an aftershock strike on each enemy, and a
  stunned tell.
- [ ] **Sound:** a zip per jump, a contact hit and an aftershock crack, with a rising pitch
  across the sequence.
- [ ] **Tuning:** cost, target count, range and stun from an arena playtest, with and without
  Overcharge. Record the values in Notes.
- [ ] Checked in the Shader Lab and the arena.
