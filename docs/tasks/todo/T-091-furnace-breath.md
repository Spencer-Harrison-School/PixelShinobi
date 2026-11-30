# T-091: Fire jutsu: Furnace Breath

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-091-furnace-breath`
- **Depends on:** T-086

## Goal

Build Furnace Breath as a finished jutsu, from gameplay through animation, visuals, sound and
tuning.

## May touch

- `game/jutsu/shapes/`: the Furnace Breath shape
- `game/data/jutsu/`
- `game/actors/player/player_animator.gd`
- `art/characters/ronin_shinobi/`: breath animation source
- `game/render/vfx/`, `game/audio/`
- `game/tests/`

## Done when

- [ ] **Gameplay:**
  - a 3 s flame stream from the character's front, using the channel state (T-086): the player
    walks, facing turns at a slowed rate;
  - ticks at a re-hit interval (about 10/s) as jutsu hits with stun-class reactions, so weak
    enemies are stunlocked;
  - high total damage;
  - Might scales damage, and Reach scales length and width;
  - the dash or a hit-stun ends it.
- [ ] **Animation:**
  - a hand-authored cast start, breath loop and end on the Ronin, layered so the legs keep
    walking;
  - it reads at game zoom.
- [ ] **Visuals:** a stream that reads as one continuous flow at pixel scale, bends with the
  turn, and lights the ground.
- [ ] **Sound:** cast start, a sustained roar loop, and the end.
- [ ] **Tuning:** cost, damage, turn rate, length and width from an arena playtest, with and
  without Combustion. Record the values in Notes.
- [ ] Checked in the Shader Lab and the arena.
