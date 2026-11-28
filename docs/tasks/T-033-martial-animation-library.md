# T-033: Two martial arts animation libraries

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-033-martial-animation-library`
- **Depends on:** T-32

## Goal

Implement the human-approved fluid martial arts plan (2026-11-28). Two styles, immediate light/heavy, deterministic stance/distance selection, no fixed combo rewards; cosmetic exchanges and timed woven infusion. Preserve T-029 motion-generation and cloth work.

## May touch

- `art/characters/shinobi/`
- `art/renders/fluid_combat/`
- `game/actors/player/`
- `game/data/taijutsu/`
- `game/debug/combat_animation_lab.gd`
- `game/debug/combat_animation_lab.tscn`
- `game/tests/actors/test_martial_animations.gd`
- `.uid` sidecars within this scope.
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`, `docs/tasks/T-029-fluid-combat-animation.md`.

## Done when

- [ ] Scoped behavior implemented and documented.
- [ ] Import and relevant GUT tests pass.
- [ ] Actual-model lab and arena evidence reviewed at pixel scale.
- [ ] Independent review completed; human merges.

## Notes

- 2026-11-28: Authorized by human instruction to implement the agreed plan. No locked design document edits.
