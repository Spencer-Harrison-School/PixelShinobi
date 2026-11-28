# T-034: Rigged melee exchanges and contact feedback

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-034-melee-exchanges`
- **Depends on:** T-33

## Goal

Implement the human-approved fluid martial arts plan (2026-11-28). Two styles, immediate light/heavy, deterministic stance/distance selection, no fixed combo rewards; cosmetic exchanges and timed woven infusion. Preserve T-029 motion-generation and cloth work.

## May touch

- `game/actors/enemies/`
- `game/actors/player/`
- `game/core/combat/hit.gd`
- `game/core/combat/melee_hitbox.gd`
- `game/core/combat/contact_choreography.gd`
- `game/core/data/enemy_def.gd`
- `game/data/enemies/`
- `game/render/combat_feedback_profile.gd`
- `game/render/default_combat_feedback_profile.tres`
- `game/render/impact_feedback.gd`
- `game/render/impact_burst.gdshader`
- `game/debug/combat_animation_lab.gd`
- `game/tests/actors/test_melee_exchanges.gd`
- `game/tests/render/test_combat_feedback.gd`
- `.uid` sidecars within this scope.
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`, `docs/tasks/T-029-fluid-combat-animation.md`.

## Done when

- [ ] Scoped behavior implemented and documented.
- [ ] Import and relevant GUT tests pass.
- [ ] Actual-model lab and arena evidence reviewed at pixel scale.
- [ ] Independent review completed; human merges.

## Notes

- 2026-11-28: Authorized by human instruction to implement the agreed plan. No locked design document edits.
