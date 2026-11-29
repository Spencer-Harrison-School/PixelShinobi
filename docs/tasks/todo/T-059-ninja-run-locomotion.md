# T-059: Ninja-run locomotion for the Ronin Shinobi

- **Owner:** claude
- **Status:** todo (waiting on the human's key-frame sheets)
- **Branch:** `claude/T-059-ninja-run-locomotion`
- **Depends on:** T-056 (Ronin in the game), T-040 (review mode)

## Goal

Replace the placeholder `run` with a proper shinobi run that looks natural and cool: arms
swept behind the back, a slight forward lean from the hips, and light, deft steps, so it reads
as a ninja at game zoom. This is the top animation priority (human, 2026-11-29). The human is
drawing key-frame sheets to work from.

## Where the clip comes from today

`run` is `rig_and_animate.run(t)` in `art/characters/shinobi/rig_and_animate.py` (0.8 s
loop). `art/characters/ronin_shinobi/export_game_glb.py` adapts it onto the Ronin rig. The new
run should be authored for the Ronin's skeleton and proportions: the 41-bone rig with its
collarbones, forearm twist and toes. Don't tune it on the old Shinobi and hope it carries over.

## May touch

- `art/characters/ronin_shinobi/` (new locomotion module, `export_game_glb.py`, `reference/locomotion/`
  for the human's sheets, `review/` captures)
- `art/characters/shinobi/rig_and_animate.py` (only to retire or hand over the old `run`)
- `game/actors/player/model/shinobi_mage.glb` (re-export only)
- `game/actors/player/player_animator.gd`, `player_controller.gd` (locomotion blending and the
  speed-to-cycle match only)
- `game/tests/actors/`
- `docs/tasks/todo/T-059-ninja-run-locomotion.md`, `docs/tasks/README.md`

## Done when

- [ ] The human's key-frame sheets are in `art/characters/ronin_shinobi/reference/locomotion/`,
      and every key pose on them has a matching frame in the clip (side-by-side images in
      `review/`).
- [ ] A looping `run` clip is built by script for the Ronin. It has the arms trailing behind
      the back, a forward lean, and light ball-of-foot contacts, with clear contact, down,
      passing and up poses.
- [ ] No foot sliding: stride length × cadence matches `move_speed` (6 m/s), and the planted
      foot stays put during contact (measured, with a test).
- [ ] Overlapping action, not a puppet: the hips lead, then the torso, shoulders and head, and
      the arms and cloth trail behind. Nothing starts and stops on the same frame. The scarf,
      coat panels and rags drag behind the spring bones.
- [ ] Starting and stopping stay responsive. Movement never waits on the animation, and the
      idle↔run blend is short. A start or stop accent is optional, but it must not delay control.
- [ ] Reviewed in the lab's review mode at game zoom (F1) and close-up, and checked against the
      readability list in T-067. It has to read as a ninja run from the silhouette alone.
- [ ] Every other clip still plays (the run is not reused by attacks). Headless import and the
      full GUT suite pass.
- [ ] The human signs off in the lab and in the arena with a controller.

## Open questions for the human

- Does the run keep its arms-back pose while the player aims or weaves? Or does weaving
  override the upper body (an upper-body layer)?
- Do we want a separate walk or slow jog for small stick tilts? Or does the run just play
  slower?
- Should the cycle speed up slightly during a dash recovery or a chain, or stay fixed?

## Notes

- Design direction from the Dreamscaper talk (see T-060): keep movement acceleration near
  instant, with no turn-in-place animation. Weight comes from the pose and the overlap, not
  from making the player wait.
