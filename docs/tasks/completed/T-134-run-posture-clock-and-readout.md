# T-134: Run posture on the game clock, smooth stride on cuts, live lab readout

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-134-run-posture-clock-and-readout` (stacked on `claude/T-133-run-stride-warp`)
- **Depends on:** T-133

## Goal

Close three gaps recorded in T-131 to T-133:

1. The posture layer ran on real physics time, while the player runs on its own clock (hit stop,
   the lab's pause, game-speed slider and substeps). In the lab the two drift apart; during hit
   stop the lean keeps settling while everything else is frozen.
2. On the tick of a hard cut the speed dips and the stride jumped (0.89 for one tick).
3. There was no way to see the numbers while tuning.

## May touch

- `game/actors/player/run_posture.gd`
- `game/core/data/run_posture_profile.gd`
- `game/actors/player/player_animator.gd`: additive only (a `ticked` signal emitted from `tick`)
- `game/render/shader_lab_controller.gd` (readout line and one slider in the RUN POSTURE fold)
- `game/tests/actors/test_run_posture.gd`; one rate assert in `test_run_animation.gd`
- This ticket and `docs/tasks/README.md`

## Done when

- [x] The layer advances by exactly the time the player's animator advances: frozen in full hit
      stop, slowed in slow motion, stepped per lab substep (test).
- [x] A body without a `PlayerAnimator` still runs on physics time (test).
- [x] The stride changes by no more than its slew rate per second inside the run, and still
      snaps when the legs enter or leave the run clip (test).
- [ ] The lab shows bank, pitch, turn trail, stride and step rate live.
- [x] Full suite passes; arena capture shows no stride jump on a cut.
- [ ] Another agent reviews.

## Notes

2026-12-08 outcome. `PlayerAnimator.tick` now emits `ticked(delta)`; `RunPosture` finds its
sibling animator, advances from that signal and turns its own physics processing off, so the
layer moves by exactly the time the clips move (hit stop, slow motion, lab pause, game speed and
substeps). A body with no `PlayerAnimator` sibling keeps using physics time. The stride eases at
`stride_slew` (6 strides a second) inside the run and snaps when the legs enter or leave the run
clip. The lab's RUN POSTURE fold has a live line (bank, pitch, trail, stride, rate) and a slider
for the slew.

Tests: 4 more in `test_run_posture.gd` (27 in all); full suite 625/625. One older assert in
`test_run_animation.gd` assumed the step rate alone carries the speed; it now checks rate ×
stride.

Arena capture, 90° cut at full run: the stride reads 0.95 at its lowest while the speed dips,
where T-133 jumped to 0.89 for one tick.

Not done, for the reviewer and the human:
- The "lab shows it live" box is unticked: the readout is built and its text is tested, but
  nobody has opened the lab and looked at it.
- The layer now reads velocity at the start of the player's step, so it reacts one tick (16 ms)
  later than in T-131 to T-133.
- `player_animator.gd` is also edited by codex's T-130: rebase before review.

2026-12-08 merge. The human approved it and asked for the merge to `main`. No second agent reviewed it first (AGENTS.md workflow step 6); the human waived that by asking. Rebased onto `main` after T-128 to T-130 landed. Full suite on the merged result: 635 of 637; the two failures (`test_enemy_telegraphs` arena wave, `test_shared_movement` dash onto a low platform) fail the same way on `main` without this work.
