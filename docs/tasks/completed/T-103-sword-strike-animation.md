# T-103: Sword Y: main-blade (jian) strike animation

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-103-sword-strike-animation`
- **Depends on:** T-095, T-083

## Goal

Hand-keyed animation for the sword's Y link: a reaching, committed strike with the jian (decision 45).

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-083's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`
- Added 2026-11-30: `game/actors/tools/rig/sword.tres` (diagonal sword grips; the strike draws both blades)

## Done when

- [x] Clip `tool_sword_strike` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] Reach and commitment over speed: a long lunge-thrust or cut with the jian; the ninjato stays
  in guard in the off hand.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.

- 2026-11-30 (claude): ready for review.
  - **Clip** `tool_sword_strike` (0.68 s, `tool_clips.py`): guard (jian point at throat height,
    ninjato low across the body) -> draw at 0.24 (coil onto the back leg, jian drawn back level
    beside the hip, ninjato up across the chest) -> contact at 0.3: a long lunge, back leg
    driving straight, main arm at full reach with the jian level along it -> held to 0.5 ->
    guard. The ninjato stays in guard in the off hand throughout.
  - `sword.tres` link: `animation_contact` 0.3, `animation_recovery` 0.5 (were the defaults);
    timings unchanged (0.2 / 0.14 / 0.34: commitment over speed, longest tool link);
    `striking_bone` now `Hand_L`, the jian hand.
  - **Diagonal sword grips:** T-095's grips held blades at a right angle to the fingers, so a
    level thrust needed a 90-degree bent wrist. Both sword grips now lie 35 degrees across the
    palm toward the fingertips (rotated about the palm centre, so the grip still sits in the
    palm), and `tool_clips.blade_hand` takes the same `tilt`.
  - Both blades come out for the strike (`ToolPiece.moves`); jian in `Hand_L` (his right),
    ninjato in `Hand_R`.
  - **Arena:** checked; the strike plays with both blades drawn, and they go back to the
    scabbard and saya after the linger.
  - Tests: two more in `test_tool_animation.gd` (strike draws both blades in the right hands,
    longest link; grips lie 35 degrees across the palm). 460/460.
- 2026-11-30: the human merged it to main (asked in conversation).
