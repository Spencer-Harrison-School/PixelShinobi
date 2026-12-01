# T-102: Giant shuriken LT: wire-steer stance

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-100-102-giant-shuriken-animations`
- **Depends on:** T-095, T-083

## Goal

An upper-body hold pose for steering the giant shuriken's wire with LT + right stick, layered over locomotion.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-083's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`
- Added 2026-11-30: `game/actors/player/player_controller.gd` (`_sync_wire_hold_stance`), `game/core/combat/giant_shuriken_projectile.gd` (`is_wire_held`, `wire_steering`, hand-palm wire target), `game/core/data/animation_catalog.gd`

## Done when

- [x] Clip `tool_giant_wire_hold` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] The throwing arm holds the wire taut and leans toward the steer direction (blend space or
  additive aim offsets); the legs keep running (the left stick still moves the player).
- [x] The wire (`WireRope`) stays attached to the hand through the whole hold.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.
- 2026-11-30 (gemini): authored looping `tool_giant_wire_hold` (0.60 s) in `tool_clips.py` and wired `PlayerAnimator.update_wire_hold()` on the upper-body layer over `idle`/`run` with smooth additive yaw/pitch lean (`Spine`, `Chest`, `UpperArm_L`) toward the right-stick steer direction (or toward the shuriken in flight when stick is neutral). `WireRope` stays pinned to `ToolMount.palm(&"Hand_L")` through the entire hold. Verified in Shader Lab captures and GUT (458/458 pass). Merged to `main` per human instruction.
