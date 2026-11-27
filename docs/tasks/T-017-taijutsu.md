# T-017: Taijutsu combo + player combat state machine

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-017-taijutsu`
- **Depends on:** T-002, T-005

## Goal

Build the player's combat state machine (idle/move, dash, taijutsu step 1–3, weave single,
weave twin, hit-stun) and the taijutsu combo from `docs/design/01-combat-and-magic.md` §2:
- a 3-hit string with lunges toward the aim direction;
- the finisher applies the nature's mark and effect;
- dash cancels recovery, and dash strikes are allowed.

## May touch

- `game/actors/player/` (except `model/`)
- `game/core/combat/` (hitbox/damage helpers)
- `game/data/taijutsu/`
- `game/tests/`

## Done when

- [ ] Every state transition is explicit and unit-tested where it's pure (combo timing windows,
      cancel rules).
- [ ] `TaijutsuDef` drives damage, lunge distance and timing windows.
- [ ] Hits apply damage to enemies through hitboxes on the `player_attacks` layer; a kill
      reports `killed_by_taijutsu`.
- [ ] Works with placeholder animation (timers); T-018's animations plug in later.

## Notes
