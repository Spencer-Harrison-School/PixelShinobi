# T-007: Grunt enemy + room encounter waves

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-007-grunt-encounters`
- **Depends on:** T-005

## Goal

Build a **grunt** melee enemy driven by `EnemyDef`:
- it approaches the player;
- it attacks with a telegraphed lunge;
- it has health and takes damage.

Add an **encounter director** that runs waves inside a room: it locks the door, spawns waves,
and unlocks the door when the room is clear.

## May touch

- `game/actors/enemies/`
- `game/rooms/encounter_director.gd`
- `game/data/enemies/`

## Done when

- [ ] 10–20 grunts at once stay readable and smooth (target 60 fps).
- [ ] The lunge telegraph reads at pixel scale: a clear wind-up pose or color flash.
- [ ] Waves are defined in data or exported variables.
- [ ] Grunts emit `died(position, killed_by_taijutsu)` for chakra wisps (T-016).

## Notes
