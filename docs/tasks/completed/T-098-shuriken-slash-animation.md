# T-098: Shuriken Y: quick slash animation

- **Owner:** claude
- **Status:** done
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
- Added 2026-11-30: `game/actors/tools/rig/shuriken.tres` (the slash draws a star)

## Done when

- [x] Clip `tool_shuriken_slash` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] Short and snappy (shorter recovery than the kunai link); the star's edge leads the arc.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.

- 2026-11-30 (claude): ready for review.
  - **Clip** `tool_shuriken_slash` (0.32 s, `tool_clips.py`): guard -> a short wind of the hand
    out to the main side at 0.22 -> a flat, fast sweep across the body at chest height, contact
    at 0.3 -> held to 0.5 -> guard. The star is pinched palm-down, so it lies flat in the arc
    and its edge leads on the thumb side.
  - `shuriken.tres` link: startup 0.08, active 0.06, recovery 0.17 (was 0.16), contact 0.3,
    recovery from 0.5. 0.31 s in all vs the kunai link's 0.57 s.
  - **Striking bone fix:** T-082's links named `Hand_R`, which is the Ronin's off hand (see
    T-096: the `_L` bones are his right). The kunai and shuriken links now strike from `Hand_L`,
    where the tool is, so hit positions and slash VFX sit on the weapon.
  - The game camera looks down, so a forward reach reads lower than it is; the sweep is pitched
    at shoulder height to land at chest height on screen.
  - **Arena:** checked; the slash plays with a star drawn and the star goes back to the pouch.
  - Tests: two more in `test_tool_animation.gd` (clip, quicker than the kunai link, star in the
    right hand with the pinch grip; tool strikes come from the tool hand). 456/456.
- 2026-11-30: the human merged it to main (asked in conversation).
