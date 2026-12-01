# T-098: Shuriken Y: quick slash animation

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-098-shuriken-slash-animation`
- **Depends on:** T-095, T-082

## Goal

Hand-keyed animation for the shuriken's Y link: a quick close slash holding a shuriken.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-082's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`

## Done when

- [ ] Clip `tool_shuriken_slash` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [ ] Short and snappy (shorter recovery than the kunai link); the star's edge leads the arc.
- [ ] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [ ] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [ ] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.
