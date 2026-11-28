# T-033: Two martial arts animation libraries

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-033-martial-animation-library`
- **Depends on:** T-032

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

- [x] Scoped behavior implemented and documented.
- [x] Import and relevant GUT tests pass.
- [ ] Actual-model lab and arena evidence reviewed at pixel scale.
- [x] Independent agent review completed.
- [ ] Human visual/controller acceptance.
- [x] Human authorized merge to main (2026-11-28).

## Notes

- 2026-11-28: Authorized by human instruction to implement the agreed plan. No locked design document edits.

- 2026-11-28: Added 24 authored phase-aligned clips at 60 fps, two twelve-move Resource libraries and a reproducible actual-model pixel lab. All 39 exported clips pass rig/material/finite-pose validation; 106 GUT tests pass. Forward+ captures run on RTX 4060. These authored libraries are an initial playable art pass; human visual acceptance and final contact/footwork polish remain open. Player body collision now includes enemies to prevent attack travel passing through targets.

- 2026-11-28: Integrated independent review complete (131/131 tests rerun by reviewer). See `art/renders/fluid_combat/REVIEW.txt` and captures/timing JSON for evidence and remaining human acceptance. No merge performed.

- 2026-11-28: Human requested merge to main together with T-036 shader-lab integration. Implementation/review complete; remaining human visual/controller acceptance is still open, so status remains review.

- Merged implementation: main merge `3c82be8` (2026-11-28), including T-036 live shader lab. Human visual/controller acceptance remains open; no unsupported art-quality signoff is implied by merge.

- 2026-11-28: Closed during board cleanup at the human's request. Code is on main. Unchecked acceptance items were not verified; they are carried into T-038.
