# T-102: Giant shuriken LT: wire-steer stance

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-102-giant-shuriken-wire-stance`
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

## Done when

- [ ] Clip `tool_giant_wire_hold` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [ ] The throwing arm holds the wire taut and leans toward the steer direction (blend space or
  additive aim offsets); the legs keep running (the left stick still moves the player).
- [ ] The wire (`WireRope`) stays attached to the hand through the whole hold.
- [ ] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [ ] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [ ] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.
