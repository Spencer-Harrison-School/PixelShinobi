# T-104: Sword B: twin spin animation

- **Owner:** claude
- **Status:** done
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
- Added 2026-11-30: `game/core/data/animation_catalog.gd` (`phase_clips`, the spin's three
  clips), `game/actors/tools/rig/sword.tres` (the spin draws both blades)

## Done when

- [x] Clips `tool_sword_spin_start`, `tool_sword_spin` and `tool_sword_spin_end` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] Startup, a looping spin and recovery as separate clips, so invulnerability can follow the spin
  only (combat model) and the dash can cancel recovery.
- [x] Both blades extended so the silhouette matches the circular AoE; travels half the dash.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.

- 2026-11-30 (claude): ready for review.
  - **Clips** (`tool_clips.py`): `tool_sword_spin_start` (0.14 s: wind the body the other way
    with both blades crossed in front, sink, then unwind and fling the arms out),
    `tool_sword_spin` (0.3 s loop: one full turn about the hips at constant speed, arms level to
    both sides with both blades straight out along them, palms down: the silhouette is the
    hit circle), `tool_sword_spin_end` (0.28 s: brake with a short overshoot as the arms swing
    in, settle into the sword guard).
  - **Phase playback:** `PlayerAnimator` plays a move by phase when `<clip>_start` and
    `<clip>_end` exist (`AnimationCatalog.phase_clips`): the start clip over startup, the loop
    through the active window (two turns in 0.6 s), the end clip over recovery. So the spin
    visuals line up with T-083's invulnerability (active only) and dash cancel (recovery).
  - `sword.tres` spin: `animation` `tool_sword_spin` (was the `light_3` placeholder),
    `striking_bone` `Hand_L`; timings unchanged. Both blades come out for it.
  - **Arena:** start 8 frames, loop 37, end 17 at 60 Hz; travels 2.0 m (half the 4 m dash).
  - Tests: one more in `test_tool_animation.gd` (clips listed, two turns per active window,
    each phase plays its clip, the loop wraps). 461/461.
- 2026-11-30: the human merged it to main (asked in conversation).
