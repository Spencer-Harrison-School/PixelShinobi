# T-032: Deterministic free attack chaining

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-032-fluid-taijutsu`
- **Depends on:** T-017, T-018

## Goal

Implement the human-approved fluid martial arts plan (2026-11-28). Two styles, immediate light/heavy, deterministic stance/distance selection, no fixed combo rewards; cosmetic exchanges and timed woven infusion. Preserve T-029 motion-generation and cloth work.

## May touch

- `game/core/data/taijutsu_move.gd`
- `game/core/data/taijutsu_style.gd`
- `game/core/data/scroll_def.gd`
- `game/core/combat/taijutsu_router.gd`
- `game/core/combat/taijutsu_selector.gd`
- `game/core/combat/chakra_bar.gd`
- `game/core/combat/melee_hitbox.gd`
- `game/actors/player/`
- `game/data/taijutsu/`
- `game/tests/core/test_taijutsu_router.gd`
- `game/tests/core/test_chakra_bar.gd`
- `game/tests/actors/test_player_combat.gd`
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

- 2026-11-28: Implemented deterministic stance/distance/history selector, phase router with latest-input buffer and immediate heavy, resource migration, collision-owned travel and locked strike facing. Removed live finisher/rhythm/charge rewards. Animation samples phase markers with bounded bone-pose transition blends. All 104 GUT tests pass after adapting fixed-string expectations.

- 2026-11-28: Integrated independent review complete (131/131 tests rerun by reviewer). See `art/renders/fluid_combat/REVIEW.txt` and captures/timing JSON for evidence and remaining human acceptance. No merge performed.

- 2026-11-28: Human requested merge to main together with T-036 shader-lab integration. Implementation/review complete; remaining human visual/controller acceptance is still open, so status remains review.

- Merged implementation: main merge `3c82be8` (2026-11-28), including T-036 live shader lab. Human visual/controller acceptance remains open; no unsupported art-quality signoff is implied by merge.

- 2026-11-28: Closed during board cleanup at the human's request. Code is on main. Unchecked acceptance items were not verified; they are carried into T-038.
