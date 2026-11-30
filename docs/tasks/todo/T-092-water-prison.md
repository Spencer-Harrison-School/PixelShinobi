# T-092: Water jutsu: Water Prison

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-092-water-prison`
- **Depends on:** T-086

## Goal

Build Water Prison as a finished jutsu, from gameplay through animation, visuals, sound and
tuning.

## May touch

- `game/jutsu/shapes/`: the Water Prison shape
- `game/data/jutsu/`
- `game/actors/player/player_animator.gd`
- `game/actors/enemies/`: the trapped presentation only (lift and in-place reactions)
- `art/characters/ronin_shinobi/`: cast animation source
- `game/render/vfx/`, `game/audio/`
- `game/tests/`

## Done when

- [ ] **Gameplay:**
  - traps enemies in an area at the aim point (radius tunable) for 3 s;
  - uses `EnemyControl`'s trapped state, including elite ×0.5 and boss immunity, where bosses
    still take the ticks;
  - continuous damage ticks as after-effects;
  - trapped enemies can be hit and play reactions in place;
  - Might scales damage, and Reach scales the radius.
- [ ] **Animation:**
  - a hand-authored cast pose on the Ronin;
  - trapped enemies float inside the spheres and play reactions in place.
- [ ] **Visuals:** spheres that read as water at pixel scale, wobble on hits, and burst at the
  end.
- [ ] **Sound:** cast, sphere forming, muffled hits inside the sphere, burst.
- [ ] **Tuning:** cost, radius and tick damage from an arena playtest, with and without Chakra
  Flow. Record the values in Notes.
- [ ] Checked in the Shader Lab and the arena.
