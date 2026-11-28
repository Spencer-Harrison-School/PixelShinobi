# T-035: Woven elemental infusion and integrated combat lab

- **Owner:** codex
- **Status:** done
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

- [x] Scoped behavior implemented and documented.
- [x] Import and relevant GUT tests pass.
- [ ] Actual-model lab and arena evidence reviewed at pixel scale.
- [x] Independent agent review completed.
- [ ] Human visual/controller acceptance.
- [x] Human authorized merge to main (2026-11-28).

## Notes

- 2026-11-28: Authorized by human instruction to implement the agreed plan. No locked design document edits.

## Integration scope clarification before editing

- `game/core/input/game_input.gd`: explicit cast and clear actions using free pilot bindings (RB/E and Back/Backspace), retaining existing attack/dodge/weave controls until T-028 settles its layout.
- `game/jutsu/spawner/jutsu_spawner.gd`: stage/validate shape before chakra spend.
- `game/ui/combat_hud.gd`, `game/tests/ui/test_combat_hud.gd`, `game/tests/actors/test_player_combat.gd`: show and test preparation/infusion.
- `art/renders/fluid_combat/`: integration evidence and profiling notes.
- Final integration may correct defects in T-032–T-034 files; record any such fixes here before editing.

Prepared casting uses the current fixed sign recipes; reusable gesture recognition remains T-028. The pilot bindings are temporary and do not settle T-028’s shoulder ergonomics.

- Integration defect scope (before corrections): `game/core/data/taijutsu_move.gd`, `game/data/taijutsu/`, `game/tests/actors/test_martial_animations.gd`, `art/characters/shinobi/rig_and_animate.py`, `art/characters/shinobi/animation_manifest.json`, `art/characters/shinobi/martial_moves.json`, `game/actors/player/model/shinobi_mage.glb`: tighten active queries around actual striking limbs; distinct side-kick posing and centerline hand contact. The root-authored boxes overreached compact strikes during frame-step inspection.

- Additional regression scope: `game/tests/actors/test_melee_exchanges.gd` adapts physical contact placement to the corrected limb query.

- Independent review correction scope: `game/render/impact_feedback.gd`, `game/tests/render/test_combat_feedback.gd` anchor confirmed bursts/audio in world space instead of following the attacker.

- Independent review correction scope: `game/actors/enemies/sparring_partner.gd` preserves local target holds before recoil playback; player slash uses committed strike facing. Gameplay hit-stun remains immediate.

- Prepared-input integration scope: `game/core/weave/weave_input.gd` exposes a lock/reset while one technique is ready so raw weaving cannot emit misleading HUD events or later replay a stale release. Gesture recognition/content is unchanged.

- Review/profiling source scope: `art/renders/fluid_combat/profile_arena.gd` is a reproducible automated baseline/current arena timing harness. Source is not required by runtime.

- Final lifecycle corrections: lock raw weaving during dash/hit-stun/death, resume aim only after stick neutral on weave exit, and explicitly end ordinary interrupted weaving so chakra recharge cannot remain paused. These are prepared-cast integration fixes, not the deferred gesture recognizer.

- 2026-11-28: Integrated independent review complete (131/131 tests rerun by reviewer). See `art/renders/fluid_combat/REVIEW.txt` and captures/timing JSON for evidence and remaining human acceptance. No merge performed.

- Handoff scope: T-032/T-033/T-034 task notes and checkboxes are updated with the integrated review evidence; their human art/controller acceptance remains unchecked.
- 2026-11-28: Completed infusion, prepared fixed-recipe casts, HUD and lab integration. Final import, reproducible Blender export, all 39 clip validations, 131 GUT tests and independent review pass. Committed as the final stacked implementation branch; human merge and visual/controller acceptance remain pending.

- 2026-11-28: Human requested merge to main together with T-036 shader-lab integration. Implementation/review complete; remaining human visual/controller acceptance is still open, so status remains review.

- Merged implementation: main merge `3c82be8` (2026-11-28), including T-036 live shader lab. Human visual/controller acceptance remains open; no unsupported art-quality signoff is implied by merge.

- 2026-11-28: Closed during board cleanup at the human's request. Code is on main. Unchecked acceptance items were not verified; they are carried into T-038.
