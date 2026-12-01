# T-101: Giant shuriken B: slow throw and catch animations

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-100-102-giant-shuriken-animations`
- **Depends on:** T-095, T-083

## Goal

Hand-keyed animations for throwing the giant shuriken (B) and catching it when it returns.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-083's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`
- Added 2026-11-30: `game/core/combat/giant_shuriken_projectile.gd` (`set_visual`, hand-palm wire start, return catch callback), `game/actors/player/player_controller.gd` (detach giant shuriken on throw, `on_giant_shuriken_caught`), `game/core/data/animation_catalog.gd`

## Done when

- [x] Clips `tool_giant_throw` and `tool_giant_catch` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] A heavy wind-up and release (release frame marked; the wire starts from the hand).
- [x] A catch clip for when it flies back to the hand.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.
- 2026-11-30 (gemini): authored `tool_giant_throw` (0.60 s; wind-up -> release at 0.40 -> hold to 0.50 -> follow-through) and `tool_giant_catch` (0.34 s; reach -> snatch recoil -> settle on upper-body layer). On B release, `ToolMount.detach` hands the real `giant_shuriken.glb` to `GiantShurikenProjectile.set_visual` (flat in XZ, spinning around Y) with `WireRope` pinned from `Hand_L` palm to the `Wire` socket. On return catch, the shuriken redraws into hand and plays `tool_giant_catch` layered over locomotion. Verified in Shader Lab captures and GUT (458/458 pass). Merged to `main` per human instruction.
