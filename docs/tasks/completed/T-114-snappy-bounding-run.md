# T-114: Snappy bounding run: faster feet and arms tucked to the body

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-114-snappy-run`
- **Depends on:** T-109 (done)

## Goal

The base run reads floaty. Make the feet much stronger and snappier, at least twice the step
rate, with a clearly airborne frame between steps (a bounding run, as in the human's reference),
and tuck the swinging arms in tighter to the body. Presentation only: run speed is unchanged.

## May touch

- `art/characters/ronin_shinobi/locomotion.py` (run cycle authoring)
- `art/characters/ronin_shinobi/dash.py`, `export_game_glb.py` (only if the run handoffs need it)
- `game/actors/player/model/shinobi_mage.glb` (generated export) and its `.import`
- `game/actors/player/player_animator.gd` (run playback exports only, if needed)
- `game/render/shader_lab_controller.gd` (run speed and cadence sliders; added at the human's request 2026-12-02)
- `game/tests/actors/test_locomotion.gd`, `test_run_animation.gd`
- `game/tests/capture_t109_run.gd` (reused for captures) or a `capture_t114_run.gd` beside it
- This ticket, `docs/tasks/README.md`

## Done when

- [x] The run's step rate is at least twice T-109's (cycle of two steps ≤ 21 frames, was 42), still planted for 6 m/s with no foot slide.
- [x] Each step has a visible flight phase with both feet off the floor.
- [x] Arm swing is tighter to the body: less splay, more elbow fold, compact arc, still driving against the opposite leg and clear of the coat and carried tools.
- [x] The run-start launch and dash exit still hand over continuously; run start/stop, weave and wire layering unaffected.
- [x] Movement speed, acceleration, dash and combat timing unchanged.
- [x] GLB re-exported from source with all other clips unchanged; import clean; full GUT passes.
- [x] Checked at gameplay zoom in the Shader Lab and the arena, with captures.
- [x] The human signs off on feel and asks to merge (agent review waived).

## Notes

- 2026-12-02: requested by the human ("floaty"; feet at least twice as fast; arms tighter;
  reference shows a frame with neither foot on the ground). Root cause: the T-109 cycle is 42
  frames for two steps at 6 m/s, i.e. ~2.1 m, 0.35 s per step: a slow lope.
- Branched from `claude/board-tidy` so the board stays consistent; merge that first.
- 2026-12-02 (human, mid-task): torso too upright ("skiddadling"); wants a deep sprint lean with some twist. Then: twist too strong, reduce it a lot.

## Outcome (claude, 2026-12-02)

- **Cadence:** `locomotion.py` cycle 42 → 20 frames (2.1x the step rate; ~1 m and 0.17 s per step at 6 m/s). Stance 0.24 of the cycle, touchdown/toe-off at +0.22/-0.26 m so feet land under the body. Swing path tightened: quick flick behind, heel snaps to the seat, knee punches forward. Each step is ~5 frames planted, ~5 airborne.
- **Lean and twist:** pelvis pitch 30 → 42, spine 4 → 9, chest 2 → 6 (torso ~57° from vertical, head still level). Twist reduced below T-109 at the human's request: pelvis/spine/chest yaw 6/5/4 (were 10/9/7). All are named constants at the top of `locomotion.py`.
- **Arms:** splay 20 → 10, clavicle shrug 12 → 7, elbow bend -65 → -82, swing 52 → 46. Still opposite-leg drive; T-109 hand-travel tests pass.
- **Handoffs:** the GLB imports animation at 30 fps (`animation/fps=30`), so the 20-frame run is stored as 10 poses; handoff phases must sit on 0.1 steps. `RUN_ENTRY` (dash) 0.85 → 0.9, `LAUNCH_ENTRY` 0.66 → 0.7, matched in `player_animator.gd`. The skid stop draws its nominal first key from a new `LAND_ENTRY` 0.8, since it blends from the live pose anyway and 0.9 put the right toe below the braced heel.
- **Unchanged:** movement speed, acceleration, dash, combat timing; `run_cycle_speed` stays 6 m/s.
- **Validation:** Blender 5.3 export, 38 clips; import clean; full GUT **543/543**. `test_run_animation.gd` now samples the run's real frame count instead of a hard-coded 42. Shader Lab review, Lab play and arena play captured with `tests/capture_t109_run.gd` (all four tools, wire/weave, dashes); no script errors.
- **Needs:** another agent's review and the human's feel check in game. Possible follow-up: raising the GLB import to 60 fps would keep all 20 run poses.
- **Shader Lab tuning (human request):** COMBAT → tuning now has "Run speed" (player ground speed, 3–12 m/s) and "Run cadence" (run clip rate at full speed, 1.0x = 6 steps/s). A readout shows steps/s, metres a step, the speed the feet stay planted at, and any slide. Lab-only; nothing is saved. Once the human picks a speed and cadence, set `PlayerController.move_speed` and re-author the stride (`RUN_SPEED`, `LAND_F`/`LIFT_F`, swing keys) so the feet plant at that pair.
- **New defaults (human, 2026-12-02):** run speed **9 m/s** (`PlayerController.move_speed`, `PlayerAnimator.run_cycle_speed`, `locomotion.RUN_SPEED`), camera ortho size **11** (first zoom step 11), internal resolution **960×540** (first preset in the Lab and arena; 640×360 kept as a preset). The run keeps 6 steps/s, so the stride is re-authored to 1.5 m a step (contact +0.34/-0.38 m, longer swing keys). Acceleration 150 → 225 so full speed still arrives in ~2.4 frames. `run_rate_range.x` 0.55 → 0.38 so the 3.5 m/s enemies, which share the clip, keep planted feet (their steps are now slower and longer). Decision 50 records the change against the locked rendering spec.
- Tests updated for the new defaults: render-profile defaults, run-rate at 75% speed; `test_pixel_presentation.gd` pins its profile to 640×360 because its overscan maths is worked out there. Full GUT **543/543**; Lab and arena captures at the new defaults show no script errors.

## Closeout (2026-12-02)

- The human approved the result and asked for it to be committed and merged. No separate agent review was run; the human waived it by requesting the merge.
