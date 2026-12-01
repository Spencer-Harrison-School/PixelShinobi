# T-096: Kunai Y: stronger melee link animation

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-096-kunai-link-animation`
- **Depends on:** T-095, T-082

## Goal

Hand-keyed animation for the kunai's Y link: a stronger melee follow-up than a light attack.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-082's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`
- Added 2026-11-30 (see notes): `game/actors/tools/` (ToolMount draws on tool moves; rig data),
  `game/core/data/animation_catalog.gd` (a Ninja tools section, so the GLB/catalog test holds),
  `game/render/shader_lab_controller.gd` (`--capture-tool-clip`)

## Done when

- [x] Clip `tool_kunai_link` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] A committed stab or slash with the kunai, heavier than a light hit; ends back in guard.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.

- 2026-11-30 (claude): ready for review.
  - **Clip** `tool_kunai_link` (0.56 s), `art/characters/ronin_shinobi/tool_clips.py`: guard ->
    coil (sink onto the back leg, kunai chambered at the hip, off hand reaching to measure) ->
    contact at 0.34 (lunge off the back leg, chest turns through, rising stab at full reach, off
    hand pulls back) -> held to 0.55 -> back to guard. `kunai.tres`: startup 0.17, active 0.1,
    recovery 0.3 (was 0.14 / 0.1 / 0.28), contact 0.34, recovery from 0.55; heavier than a light
    (0.57 s vs 0.47 s, 10 vs 6 damage).
  - **tool_clips.py** is the shared base for T-096 to T-104: key poses with per-segment easing
    over `RoninWeaveSolver`; blade-held hands are written by blade and palm direction and
    turned into the T-095 grip's hand frame.
  - **Handedness (affects T-095).** The rig's `_R` bones are the Ronin's anatomical LEFT: he
    faces +Z in Godot with `Hand_R` at +X, and the garments already treat +X as the wearer's
    left (decision 2). T-095 had put the main tools in `Hand_R`, i.e. his left hand. The rig
    data now puts the jian, kunai, shuriken and giant shuriken in `Hand_L` (his right), the
    ninjato in `Hand_R`, and mirrors the carry spots (holster and pouch on his right hip, jian
    hilt over his right shoulder). Clips are written the intuitive way round and mirrored
    (`tool_clips.mirror`). Existing clip names (`mawashi_geri("R")` etc.) are untouched.
  - **Drawing in play:** `ToolPiece.moves` lists the moves that use a piece (`kunai_link` for
    now). `PlayerAnimator.play_move` calls `ToolMount.use_for_move`; any other clip calls
    `release()`, which stows after `stow_delay` (0.6 s); a weave stows at once (open hands).
    `tool_rigs.tres` now references the per-tool rig files instead of embedding copies (the T-095
    generator had inlined them, so edits to `kunai.tres` never reached the game).
  - **Lab:** `-- --capture-tool-clip=<clip>,<tool>[,<grip>] --capture-dir=<dir>` saves side and
    front three-quarter stills at eight beats with the tool drawn. The clip is also in the
    animation list (Ninja tools section) for review mode.
  - **Arena:** checked; Y plays the clip with the kunai drawn, the holster shows 2, and the
    kunai is back in the holster (3) after the linger.
  - Tests: `test_tool_animation.gd` (clip baked and listed, link plays with the kunai in the
    right hand, heavier than a light, chain resumes), `test_tool_mount.gd` updated for the
    main hand and the move/stow timer. 415/415.
  - Open: from the front three-quarter the stab points at the camera, so it reads best from the
    side and the game camera; worth a look in play.
- 2026-11-30: the human merged it to main (asked in conversation).
