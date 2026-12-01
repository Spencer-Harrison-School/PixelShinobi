# T-101: Giant shuriken B: slow throw and catch animations

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-101-giant-shuriken-throw-animation`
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

## Done when

- [ ] Clips `tool_giant_throw` and `tool_giant_catch` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [ ] A heavy wind-up and release (release frame marked; the wire starts from the hand).
- [ ] A catch clip for when it flies back to the hand.
- [ ] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [ ] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [ ] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.
