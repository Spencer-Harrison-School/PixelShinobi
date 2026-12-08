# T-131: Run posture layer (bank, plunge and rear-up on a spring)

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-131-run-posture-layer`
- **Depends on:** none

## Goal

The run feels stiff when steering (human, 2026-12-08): the body holds the same baked pose
whatever the player does with the stick. Add a visual-only posture layer that leans the body
into every change of velocity (bank into a cut, plunge into a start or reversal, rear up on a
stop) and settles on a spring, without changing how the character moves or how fast it responds.

## May touch

- `game/actors/player/run_posture.gd`, `run_posture_modifier.gd`, `run_posture_spring.gd` (new)
- `game/core/data/run_posture_profile.gd` (new), `game/data/movement/run_posture.tres` (new)
- `game/actors/player/player.tscn` (one new child node)
- `game/render/shader_lab_controller.gd` (a RUN POSTURE fold in the combat tuning panel)
- `game/tests/actors/test_run_posture.gd` (new)
- This ticket and `docs/tasks/README.md`

Not touched: `player_controller.gd` and `player_animator.gd` (codex's T-130 jump is editing
both), the run clip, the GLB.

## Design

- Acceleration is 225 m/s² and facing snaps to the stick, so real acceleration is a two-frame
  spike. The layer treats each change of velocity as a **kick** to a damped spring: the lean
  swings in over about a tenth of a second, overshoots a little and settles. Control is
  unchanged.
- The lean is one horizontal vector kept in world space, so a snap turn doesn't snap the lean.
  Launch, brake and bank each have their own peak angle in the profile.
- It is applied after the clip is sampled, as a `SkeletonModifier3D` ahead of the cloth: part at
  the hips about a point on the floor (so the feet stay close to their plants), the rest up the
  spine and chest (so the body curves into the turn instead of tipping like a board), and the
  head is turned part of the way back to stay level.
- Only velocity changes in the Move state kick it. Attacks, dashes and casts keep their authored
  poses; whatever lean is left decays through them.

## Done when

- [x] Cutting 90° at a full run banks the body into the turn and settles with no visible pop.
- [x] Starting, stopping and reversing each read differently (plunge, rear-up, plunge the other way).
- [x] Movement speed, acceleration, facing and attack timing are unchanged (tests).
- [x] The planted foot moves less than 5 cm at the default peak angles (test).
- [x] A still character settles to exactly the authored pose (test).
- [x] Every number is a field on `RunPostureProfile`, with live sliders in the Shader Lab.
- [ ] Checked in the Shader Lab and the arena at game zoom.
- [ ] Another agent reviews (waived by the human at merge); the human approves the feel (approved 2026-12-08).

## Notes

2026-12-08. Opened from the human's "run feels stiff" after reviewing a pasted proposal for a
procedural locomotion system. Scope decisions agreed in that conversation: no move to
`AnimationTree` (manual sampling keeps contact frames exact), no foot or terrain IK (flat
arenas, feet already planted by construction), no jump or crouch here (T-130 owns the jump).
Follow-ups not in this ticket: a jog clip phase-matched to the run for slow stick tilt, and
stride handling above the 1.45× playback clamp for Lightning speed stacks.

Board note: `main` still says "next: T-126"; T-126 to T-130 are on other branches. This branch
sets it to T-132; expect a one-line conflict in `docs/tasks/README.md` at merge.

2026-12-08 outcome. Built as `RunPosture` (node on the player, reads the body's velocity),
`RunPostureSpring` (the lean, no nodes, exact damped-spring step so it is the same at any frame
rate) and `RunPostureModifier` (first `SkeletonModifier3D` on the rig). Numbers live in
`data/movement/run_posture.tres` (all defaults of `RunPostureProfile`). The Shader Lab has a
RUN POSTURE fold under COMBAT TUNING with a toggle and eight live sliders; they edit the shared
profile for the session and are not saved.

Measured in the arena at 60 Hz, default profile, driving the real controller:
- 90° cut at full run: bank peaks at 14.5° with 6.3° of plunge about 0.1 s after the cut, back
  through upright by 0.25 s, swings 1.2° past and settles.
- 180° reversal: 12.9° plunge into the new direction.
- Letting go at full run (skid): 6.5° rear-up, on top of the `dash_land` clip.
- Start from standing: 6.5° plunge, on top of `run_launch`.
- Planted toe moves at most 2.9 cm at the peak angles (test).

Tests: `test_run_posture.gd`, 10 tests; full suite 608/608. The suite prints 17 "Trying to cast
a freed object" script errors from `storm_rush_shape.gd`; they are not from this branch's files.

Not done, for the reviewer and the human:
- The Shader Lab check is by the lab's own tests loading the scene with the new fold; nobody has
  moved the sliders by hand yet. The arena check is by capture strips, not by playing it.
- The feel (how much bank, how springy) is the human's call; the defaults are a first guess.
- The spring runs on real time, so it keeps settling through hit stop and a lab pause.
- T-130's jump: the hips tip about a floor point, which will look wrong in the air. When T-130
  merges, scale `hips_share` to zero while airborne.

2026-12-08 merge. The human approved it and asked for the merge to `main`. No second agent reviewed it first (AGENTS.md workflow step 6); the human waived that by asking. Rebased onto `main` after T-128 to T-130 landed. Full suite on the merged result: 635 of 637; the two failures (`test_enemy_telegraphs` arena wave, `test_shared_movement` dash onto a low platform) fail the same way on `main` without this work.
