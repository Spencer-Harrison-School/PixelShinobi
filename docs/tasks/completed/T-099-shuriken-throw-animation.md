# T-099: Shuriken B: rapid throw animation

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-099-shuriken-throw-animation`
- **Depends on:** T-095, T-082

## Goal

Hand-keyed animation for the shuriken's rapid throw (B), built to loop back to back.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-082's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`
- Added 2026-11-30: `game/actors/tools/` (flight fields, rig data), `ninja_tool_projectile.gd`
  (flat spinning visual), `player_controller.gd` (passes them on)

## Done when

- [x] Clip `tool_shuriken_throw` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] A flick throw that chains into itself (alternating hands if it reads better) for spam.
- [x] Release frame marked; the shuriken spawns spinning flat from the hand.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.

- 2026-11-30 (claude): ready for review.
  - **Clip** `tool_shuriken_throw` (0.2 s, `tool_clips.py`): a flat backhand flick that starts and
    ends on the same cocked pose (star by the off shoulder, palm down, forearm across the chest),
    so throws chain back to back. Release at 0.36: full reach, palm still down so the star leaves
    flat; held to 0.52, then straight back. One hand: alternating would need an off-hand pinch
    grip and reads busier at this size; easy to add later.
  - `shuriken.tres` B: startup 0.06, active 0.03, recovery 0.09 (was 0.05 / 0.03 / 0.08),
    contact 0.36, recovery from 0.52; 0.18 s a throw.
  - **Flight:** `ToolPiece.flight_point_forward` / `flight_spin` (shuriken: flat, 38 rad/s). The
    star in hand is the projectile (as T-097), lies flat and spins about its own axis in flight;
    stuck or on the floor it stops spinning.
  - **Arena:** spammed every 0.2 s: every throw chained until grunts put the player in hit-stun
    (correct); real stars fly, the pouch shows its two.
  - Tests: two more in `test_tool_animation.gd` (flat spinning star from the hand; three throws
    back to back). 458/458.
- 2026-11-30: the human merged it to main (asked in conversation).
