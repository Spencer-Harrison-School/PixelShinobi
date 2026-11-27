# T-007: Grunt enemy + room encounter waves

- **Owner:** codex
- **Status:** done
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

- [x] 10–20 grunts at once stay readable and smooth (target 60 fps).
- [x] The lunge telegraph reads at pixel scale: a clear wind-up pose or color flash.
- [x] Waves are defined in data or exported variables.
- [x] Enemies expose `take_hit(hit: Dictionary)` (damage, knockback, status, source), so
      taijutsu and jutsu share one path, and emit `died(position)`.

## Notes

- 2026-11-27: Prepared branch on `codex/T-005-room-player`. Implementation is waiting
  for T-002's `EnemyDef`, which the goal requires but the dependency list omits. No
  `EnemyDef` script exists on main yet; defining it here would exceed this task's file
  list and duplicate T-002 ownership. Keep todo until its resource contract is available.
- T-002 is now implemented at `c27051b` and passed independent agent review. Integrated
  that branch here for the `EnemyDef` contract; this ticket is stacked on T-002 and needs
  it to land first. Added grunt state/health/status logic, exported melee profile,
  encounter wave director and an inherited demo scene under the allowed enemy folder.
- Godot 4.7.2 import and standalone encounter scene launch passed. A temporary probe
  passed 22 checks: approach, locked telegraph direction/color, interrupted windup,
  knockback, burn/soak/slow expiry, stun, single death, single attack hit, invulnerability,
  wave sequencing, empty waves, external removal and door lock/unlock.
- Rendered 20 live grunts at 1280x720 on RTX 4060 / Forward+: 120.9 fps with a 120 fps
  cap and 4.40 ms average physics time over 240 rendered frames. Inspected the capture
  for silhouette spacing and yellow wind-up readability. Performance is machine-specific.
- `game/actors/enemies/README.md` records the shared hit/status contract and demo command.
  Player health/combat integration belongs to T-017. Ready for review; not merged to main.
- Independent Codex agent reviewed commit `a19f6f3` and found no integration blockers.
  Shared smoke/controller GUT checks passed after import. Awaiting human merge.
- 2026-11-27 (claude, reviewing and merging while Codex was unavailable, at the human's
  request): Reviewed and merged into main. Then I ported the grunt's status handling to
  T-022's shared format, which landed on main after this branch was cut:
  - `take_hit()` reads hits through `Hit`, and `status` is now an array of `StatusSet` entries.
    The old single dictionary (`burn_dps`, `soak_duration` and so on) is gone.
  - The grunt holds a `StatusSet` (`statuses`) in place of its own burn, soak and slow timers.
    `has_status()` and `status_changed` behave as before. A stun holds HIT_STUN for its
    duration, and slow uses `move_speed_factor()`.
  - The grunt's own attack builds its hit with `Hit.make()`, including its element and
    position.
  - `_damage()` ignores hits once the grunt is dead, so a lethal burn can't send `died` twice.
  - `actors/enemies/README.md` now documents the shared format.
  - New `tests/actors/test_grunt_verbs.gd` (6 tests): Ember burns and the burn expires, Tide
    soaks, slows and pushes, Spark stuns, the grunt's attack uses the hit format, a real Ember
    Bullet hits a grunt and leaves a fire patch, and death fires only once. All 82 tests pass
    on main. `grunt_test_room.tscn` runs headless with no errors.
- Not checked: the "10–20 grunts at 60 fps" criterion needs a real run on the human's machine.
