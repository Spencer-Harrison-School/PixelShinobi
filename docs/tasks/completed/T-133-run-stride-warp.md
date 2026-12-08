# T-133: Run stride warping (slow and fast runs change step length)

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-133-run-stride-warp` (stacked on `claude/T-132-run-turn-and-speed-posture`)
- **Depends on:** T-132

## Goal

The run clip is one stride (1.5 m a step) built for 9 m/s. Today a different speed only changes
how fast the clip plays: a slow tilt is the sprint in slow motion, and past 1.45× the rate is
clamped and the feet slide (Lightning speed stacks). Share a change of speed between step rate
and step length instead, by warping the stride on the rig, so a slow run takes shorter, still
brisk steps and a fast run reaches further. Feet stay planted. No new clip and no GLB export.

## May touch

- `game/actors/player/run_posture.gd`, `run_posture_modifier.gd`
- `game/core/data/run_posture_profile.gd`
- `game/actors/player/player_animator.gd`: additive only (two exported fields, `run_stride_for`,
  `locomotion_clip`, and `run_rate_for` dividing by the stride). Defaults keep today's rate, so
  enemies on `PlayerAnimator` don't change. Codex's T-130 also edits this file: rebase before review.
- `game/render/shader_lab_controller.gd` (rows in the RUN POSTURE fold)
- `game/tests/actors/test_run_posture.gd`; and the rate asserts in `test_locomotion.gd` and
  `test_run_animation.gd`, which assumed the rate alone carries the speed
- `docs/tech/combat-animation-principles.md` §12
- This ticket and `docs/tasks/README.md`

## Design

- Step rate × stride = speed ÷ authored speed. The stride takes `stride_share` of a change (as a
  power), inside `stride_range`; the rate takes the rest, inside its own clamp.
- The warp scales each ankle's fore-aft position by the stride and re-solves the leg (two-bone
  IK, knee kept in its plane, foot angle kept). A long stride lowers the hips a little so the leg
  can reach.
- It runs first, on the clean clip pose, whenever the legs are in the run clip (including under a
  weave or wire hold).

## Done when

- [x] At 40%, 70%, 100%, 130% and 160% of the authored speed the planted foot keeps the ground
      speed as well as the clip does at its own speed: the warp adds under 1% of slide (test).
- [x] At the authored speed the pose is the clip's, untouched (test).
- [x] With the layer off, the rate is exactly what it was (test).
- [x] A slow run steps faster than it did, with shorter steps (test, capture).
- [x] No knee bends backward or flips at either end of the range (test).
- [x] Profile fields with lab sliders; full suite passes; arena capture.
- [ ] Another agent reviews (waived by the human at merge); the human approves the feel (approved 2026-12-08).

## Notes

2026-12-08 outcome. `PlayerAnimator` gained `run_stride_share`, `run_stride_range`,
`run_stride_for` and `locomotion_clip`; with their defaults `run_rate_for` returns what it did, so
the sparring partner and any other `PlayerAnimator` user is unchanged. `RunPosture` pushes the
profile's stride settings to the player's animator each tick and reads back the stride;
`RunPostureModifier.apply_stride` scales the fore-aft place of the ball of each foot and re-solves
the leg with two-bone IK. Two lab sliders added. Principles doc §12 updated.

Measured (tests, on the exported rig):

| Speed ÷ authored | Step rate (was) | Stride | Slide added by the warp |
|---|---|---|---|
| 0.4 | 0.60 (0.40) | 0.66 | 0.00% |
| 0.7 | 0.82 (0.70) | 0.85 | 0.00% |
| 1.0 | 1.00 (1.00) | 1.00 | none: the clip untouched |
| 1.3 | 1.16 (1.30) | 1.13 | 0.08% |
| 1.6 | 1.39 (1.45, clamped: slid) | 1.15 | 0.00% |

In the arena at a 0.45 stick tilt: rate 0.53 with a 0.59 stride, against 0.38 (the clamp, feet
sliding) before. Tests: 5 more in `test_run_posture.gd` (23 in all); full suite 621/621. The
existing rate asserts in `test_locomotion.gd` and `test_run_animation.gd` did not need changing:
they read the animator before the posture layer has ticked.

One bug found and fixed on the way: at the shortest stride a nearly straight leg flipped its
knee. The knee now keeps the side it bent toward in the clip.

Not done, for the reviewer and the human:
- Checked by tests and an arena capture strip. Nobody has played it.
- On the tick of a hard cut the speed dips, so the stride reads 0.89 for one tick before
  returning to 1.0. Not visible in the strips; look for a leg twitch on cuts when playing.
- The ball of the foot wobbles up to about 2.5 cm in height through a stance in the clip itself
  (measured while writing the test). That is the clip, not the warp.
- Above about 1.67× the authored speed both limits are reached and the feet slide again.
- The lab's "Run cadence" slider (T-114) deliberately un-plants the feet; the warp follows
  whatever authored speed that slider sets.
- `player_animator.gd` is also edited by codex's T-130: rebase before review.

2026-12-08 merge. The human approved it and asked for the merge to `main`. No second agent reviewed it first (AGENTS.md workflow step 6); the human waived that by asking. Rebased onto `main` after T-128 to T-130 landed. Full suite on the merged result: 635 of 637; the two failures (`test_enemy_telegraphs` arena wave, `test_shared_movement` dash onto a low platform) fail the same way on `main` without this work.
