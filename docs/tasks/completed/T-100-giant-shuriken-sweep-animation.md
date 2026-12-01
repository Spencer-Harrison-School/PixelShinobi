# T-100: Giant shuriken Y: wide sweep animation

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-100-102-giant-shuriken-animations`
- **Depends on:** T-095, T-083

## Goal

Hand-keyed animation for the giant shuriken's Y: a wide AoE melee sweep.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-083's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`
- Added 2026-11-30: `game/actors/tools/rig/giant_shuriken.tres` (`moves` list for `ToolMount`), `game/core/data/animation_catalog.gd`

## Done when

- [x] Clip `tool_giant_sweep` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] A broad horizontal sweep with the giant shuriken held by its hub, sized to the AoE radius.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.
- 2026-11-30 (gemini): authored `tool_giant_sweep` (0.72 s) in `tool_clips.py` and baked into `shinobi_mage.glb`. Deep wide coil -> explosive horizontal sweep across the front AoE with the giant shuriken held flat by its `hub` grip on `Hand_L` -> heavy over-rotated follow-through hold -> guard. Matched `giant_shuriken.tres` (`animation_contact = 0.30`, `animation_recovery = 0.56`, `striking_bone = &"Hand_L"`), wired `ToolPiece.moves`, verified in Shader Lab captures, and added GUT tests (458/458 pass). Merged to `main` per human instruction.
