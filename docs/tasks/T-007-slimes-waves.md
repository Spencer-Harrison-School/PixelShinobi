# T-007: Slime enemy + wave director

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-007-slimes-waves`
- **Depends on:** T-005

## Goal

Build a slime enemy driven by `EnemyDef` data: it chases the player, has health, and takes
damage. Add a wave director that spawns slimes around the screen edge with rising density.

## May touch

- `game/actors/enemies/`
- `game/arena/wave_director.gd`
- `game/data/enemies/`

## Done when

- [ ] 200+ slimes run smoothly (target 60 fps). Note what you used: pooling, simple steering.
- [ ] The spawn curve is defined in data or exported variables.
- [ ] Slimes emit `died(position)` for gem and mana hooks later.

## Notes
