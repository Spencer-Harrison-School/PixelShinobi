# T-104: Sword B: twin spin animation

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-104-sword-twin-spin-animation`
- **Depends on:** T-095, T-083

## Goal

Hand-keyed animation for the twin spin: both blades (jian and ninjato) sweep in a travelling spin.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-083's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`

## Done when

- [ ] Clips `tool_sword_spin_start`, `tool_sword_spin` and `tool_sword_spin_end` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [ ] Startup, a looping spin and recovery as separate clips, so invulnerability can follow the spin
  only (combat model) and the dash can cancel recovery.
- [ ] Both blades extended so the silhouette matches the circular AoE; travels half the dash.
- [ ] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [ ] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [ ] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.
