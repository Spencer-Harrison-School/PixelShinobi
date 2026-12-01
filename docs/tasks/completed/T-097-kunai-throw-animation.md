# T-097: Kunai B: throw animation

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-097-kunai-throw-animation`
- **Depends on:** T-095, T-082

## Goal

Hand-keyed animation for throwing a kunai (B), aimed along the left stick.

## May touch

- `art/characters/ronin_shinobi/`: the clip, baked by `export_game_glb.py`
- `game/actors/player/model/` (re-export only)
- `game/actors/player/player_animator.gd`: swap T-082's placeholder for the clip
- `game/data/tools/`: timing fields (startup, active, recovery) to match the clip
- `game/tests/`
- `docs/tasks/`
- Added 2026-11-30 (see notes): `game/actors/tools/` (holder follows ammo; rig data),
  `game/core/combat/ninja_tool_projectile.gd` (`set_visual`), `player_controller.gd` (the
  projectile leaves from the hand)

## Done when

- [x] Clip `tool_kunai_throw` authored on the Ronin rig with the tool in hand (T-095 mounts and grip poses).
- [x] A fast throw that releases on a marked frame; the projectile spawns at the hand on that frame.
- [x] (n/a) Works while moving (upper-body layer) if the gameplay ticket allows throwing on the move.
- [x] Hit frames match the move's timing in `game/data/tools/`; the light chain resumes after it
  (combat model, T-080 hooks).
- [x] Reads at 640×360: clear anticipation, a held contact pose, readable recovery
  (`docs/tech/combat-animation-principles.md`).
- [x] Checked in the Shader Lab (animation review, live combat) and the arena; tests pass.

## Notes

- Design open question: whether tool moves get a variant per taijutsu style. Start with one
  clip that sits between both styles; add variants only if it reads wrong with one of them.

- 2026-11-30 (claude): ready for review.
  - **Clip** `tool_kunai_throw` (0.4 s, `tool_clips.py`): guard -> cock at 0.3 (kunai back
    beside the head, chest turned away, off arm pointing at the target) -> release at 0.4 (arm
    whips through to full reach at shoulder height, blade aimed forward, weight onto the front
    leg) -> held to 0.48 -> follow-through down across the body -> guard. `kunai.tres` B move:
    startup 0.12, active 0.03, recovery 0.22 (was 0.1 / 0.03 / 0.16), contact 0.4, recovery from
    0.48, `projectile_height` 1.1 (the release hand height; was the 0.9 default).
  - **Release:** the kunai in the hand is the projectile. On the active frame the controller
    places the projectile at the hand (x/z of the kunai's `Grip`, throw height), and
    `ToolMount.detach` hands the model to `NinjaToolProjectile.set_visual`, which flies it
    point-first instead of the placeholder box. The hand opens as it lets go.
  - **Holster = ammo:** `ToolRigDef.ammo_piece` (kunai, shuriken, giant shuriken) and
    `ToolMount` follow the player's `tool_ammo_changed`: thrown kunai leave the holster and come
    back on recharge or pickup.
  - **Throwing on the move** doesn't apply: T-082's B is a committed attack state, so the throw
    is a full-body clip. If the design later allows throwing while running, the throw clip can
    go on the upper-body layer like the weave.
  - **Arena:** three throws: holster 3 -> 2 -> 1, the real kunai flies and sticks, all three back
    after recharge.
  - Tests: three more in `test_tool_animation.gd` (release from the hand with the real model,
    holster follows ammo, clip baked and timed). 454/454.
- 2026-11-30: the human merged it to main (asked in conversation).
