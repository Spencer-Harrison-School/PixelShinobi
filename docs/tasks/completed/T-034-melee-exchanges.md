# T-034: Rigged melee exchanges and contact feedback

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-034-melee-exchanges`
- **Depends on:** T-033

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

- [x] Scoped behavior implemented and documented.
- [x] Import and relevant GUT tests pass.
- [ ] Actual-model lab and arena evidence reviewed at pixel scale.
- [x] Independent agent review completed.
- [ ] Human visual/controller acceptance.
- [x] Human authorized merge to main (2026-11-28).

## Notes

- 2026-11-28: Authorized by human instruction to implement the agreed plan. No locked design document edits.

- Scope clarification: `art/renders/fluid_combat/` stores this task’s generated visual evidence. The first exchange capture was written there before this scope note; no pre-existing art was overwritten.

- 2026-11-28: Added mage-rig sparring opponent, preserved grunt damage/telegraph/state logic, deterministic cosmetic hand-contact compatibility, directional recoil, private material response, bounded impact shader/audio and optional rumble/camera impulse. Local animation holds never modify simulation time. Regression suite passes 112/112; human paired-animation acceptance remains open.

- 2026-11-28: Integrated independent review complete (131/131 tests rerun by reviewer). See `art/renders/fluid_combat/REVIEW.txt` and captures/timing JSON for evidence and remaining human acceptance. No merge performed.

- 2026-11-28: Human requested merge to main together with T-036 shader-lab integration. Implementation/review complete; remaining human visual/controller acceptance is still open, so status remains review.

- Merged implementation: main merge `3c82be8` (2026-11-28), including T-036 live shader lab. Human visual/controller acceptance remains open; no unsupported art-quality signoff is implied by merge.

- 2026-11-28: Closed during board cleanup at the human's request. Code is on main. Unchecked acceptance items were not verified; they are carried into T-038.
