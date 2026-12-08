# T-132: Run posture 2: turn follow-through and speed posture

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-132-run-turn-and-speed-posture` (stacked on `claude/T-131-run-posture-layer`)
- **Depends on:** T-131

## Goal

Two more pieces of the procedural locomotion proposal the human asked to carry on with
(2026-12-08), both on the T-131 layer and both visual only:

1. **Turn follow-through.** Facing snaps to the stick, so the whole body teleports to the new
   heading in one frame. Let the head look into the turn first, the chest next and the hips
   last, catching up in about a tenth of a second.
2. **Speed posture.** The run clip is one pose built for 9 m/s. Stand the torso up as the run
   slows (analog tilt plays the clip at down to 0.38×, a 42° sprint lean at a walk), and lean a
   little further when the run is faster than authored (Lightning speed stacks).

Also record which parts of the proposal were adopted, and what clips must provide for these
layers, in the animation principles doc.

## May touch

- `game/actors/player/run_posture.gd`, `run_posture_modifier.gd`
- `game/core/data/run_posture_profile.gd`
- `game/render/shader_lab_controller.gd` (more rows in the RUN POSTURE fold)
- `game/tests/actors/test_run_posture.gd`
- `docs/tech/combat-animation-principles.md`
- This ticket and `docs/tasks/README.md`

Not touched: `player_controller.gd`, `player_animator.gd`, the clips, the GLB.

## Done when

- [x] A cut turns the head first and the hips last; the body is on the new heading within 0.2 s.
- [x] Attacks, dashes and casts face their target on the first frame, as before (test).
- [x] The run torso is visibly more upright at a slow tilt and unchanged at 9 m/s (test).
- [x] Planted feet don't move from the speed posture (test).
- [x] New numbers are profile fields with lab sliders.
- [x] The principles doc says what was adopted, what was not, and what clips must provide.
- [x] Full suite passes; checked by capture in the arena.
- [ ] Another agent reviews (waived by the human at merge); the human approves the feel (approved 2026-12-08).

## Notes

Not in this ticket, because each needs the Blender pipeline and a GLB re-export while T-130 is
re-exporting it: a jog clip phase-matched to the run, and stride handling above the 1.45×
playback clamp.

2026-12-08 outcome. Both pieces live in `RunPosture` and `RunPostureModifier`; new fields are on
`RunPostureProfile` (groups "Turn follow-through" and "Speed posture") with five more sliders in
the lab's RUN POSTURE fold. `docs/tech/combat-animation-principles.md` has a new §12.

Measured in the arena at 60 Hz, default profile, driving the real controller:
- 90° cut: the body trails 64° one tick after the cut, 24° at 3 ticks, 9° at 6, 3° at 9 and is on
  the heading by 15 ticks (0.25 s). Head leads by 80% of the trail, chest by 40%.
- 180° reversal: trail capped, 79° one tick after, gone by 0.25 s. The speed posture also dips 6°
  upright as the speed passes through zero.
- Stick at 0.45 (about 2.8 m/s): the torso stands 16.5° more upright than the clip.
- Hips and feet do not move from the speed posture (test, 0.1 mm).

Tests: 8 more in `test_run_posture.gd` (18 in all); full suite 616/616. The 17 script errors
from `storm_rush_shape.gd` are still printed and still not from this branch.

Not done, for the reviewer and the human:
- Checked by arena capture strips and tests. Nobody has played it or moved the sliders by hand.
- While the body trails a turn it runs a little sideways for about 0.1 s, so the feet slide for
  that moment. Set "Turn follow-through" to 0 to compare.
- The fast lean (above 9 m/s) is tested with a set velocity, not with real Lightning stacks.
- `principles.md` §2's on-screen sizes are out of date (noted in §12.4, not re-measured).

2026-12-08 merge. The human approved it and asked for the merge to `main`. No second agent reviewed it first (AGENTS.md workflow step 6); the human waived that by asking. Rebased onto `main` after T-128 to T-130 landed. Full suite on the merged result: 635 of 637; the two failures (`test_enemy_telegraphs` arena wave, `test_shared_movement` dash onto a low platform) fail the same way on `main` without this work.
