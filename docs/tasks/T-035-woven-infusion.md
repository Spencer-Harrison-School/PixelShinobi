# T-035: Woven elemental infusion and integrated combat lab

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-035-woven-infusion`
- **Depends on:** T-034

## Goal

Implement the human-approved fluid martial arts plan (2026-11-28). Two styles, immediate light/heavy, deterministic stance/distance selection, no fixed combo rewards; cosmetic exchanges and timed woven infusion. Preserve T-029 motion-generation and cloth work.

## May touch

- `game/core/combat/infusion_state.gd`
- `game/core/combat/nature_verbs.gd`
- `game/core/combat/melee_hitbox.gd`
- `game/core/data/infusion_def.gd`
- `game/core/data/jutsu_def.gd`
- `game/jutsu/shapes/infusion.gd`
- `game/jutsu/shapes/infusion.tscn`
- `game/data/jutsu/infusion.tres`
- `game/data/scrolls/infusion.tres`
- `game/data/combat/`
- `game/actors/player/`
- `game/debug/combat_animation_lab.gd`
- `game/debug/combat_animation_lab.tscn`
- `game/tests/core/test_infusion.gd`
- `game/tests/actors/test_infusion_cast.gd`
- `.uid` sidecars within this scope.
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`, `docs/tasks/T-029-fluid-combat-animation.md`.

## Done when

- [ ] Scoped behavior implemented and documented.
- [ ] Import and relevant GUT tests pass.
- [ ] Actual-model lab and arena evidence reviewed at pixel scale.
- [ ] Independent review completed; human merges.

## Notes

- 2026-11-28: Authorized by human instruction to implement the agreed plan. No locked design document edits.
