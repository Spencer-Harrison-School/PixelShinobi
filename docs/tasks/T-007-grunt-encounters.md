# T-007: Grunt enemy + room encounter waves

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-007-grunt-encounters`
- **Depends on:** T-005

## Goal

Build a **grunt** melee enemy driven by `EnemyDef`:
- it approaches the player;
- it attacks with a telegraphed lunge;
- it has health, takes damage and reacts to hits (hit-stun, knockback);
- it can carry a status from a nature verb (burning, soaked).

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
- [ ] Enemies expose `take_hit(hit: Dictionary)` (damage, knockback, status, source), so
      taijutsu and jutsu share one path, and emit `died(position)`.

## Notes
