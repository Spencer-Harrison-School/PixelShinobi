# T-045: Use the motion capture to find what the model is missing

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-045-mocap-body-gap`
- **Depends on:** T-040, T-041

## Goal

The human can tell the Shinobi model lacks parts of a real human body, and that this makes
combat look less lifelike. Use the ACCAD martial arts captures (T-041) as the yardstick. Measure
what a real fighter's body does that our skeleton can't follow and our mesh can't deform for.
Show it in the lab's review mode (T-040) by drawing the captured skeleton over the model. Turn
the findings into a concrete spec for the model rebuild. Agreed with the human on 2026-11-28.

## May touch

- `art/characters/shinobi/mocap/` (measurement script, retarget options, extracted joints)
- `art/characters/shinobi/rig_and_animate.py` (adding review-only mocap clips)
- `game/actors/player/model/shinobi_mage.glb` (re-export only)
- `game/render/` (review-mode overlay of the captured skeleton, reference data)
- `game/tests/render/`, `game/tests/actors/`
- `docs/tech/` (findings and the rebuild spec)
- `docs/tasks/todo/T-045-mocap-body-gap.md`, `docs/tasks/README.md`

## Done when

- [x] A reproducible script runs the martial arts captures through the rig and mesh and
      measures: (a) human motion the skeleton can't express, (b) where the mesh collapses or
      clips at those poses, and (c) proportions compared with the performer.
- [x] Review mode can draw the captured skeleton over the model for the mocap clips, with a
      per-frame readout of the biggest gaps.
- [x] A punch capture is in the GLB as a review-only clip, so arm and shoulder gaps can be seen.
- [x] `docs/tech/model-body-gap.md` lists the gaps by impact, with numbers, and the spec for
      the rebuilt model (bones, edge loops, shapes).
- [x] Headless import and the full GUT suite pass.

## Notes
- 2026-11-28 (claude):
  - **Measurement:** `art/characters/shinobi/mocap/body_gap.py` (Blender, about 5 min). It runs all
    59 usable ACCAD martial arts takes (306 s; 3 skipped for missing markers). It measures
    capture motion (shoulder girdle against the ribcage, forearm twist, ball-of-foot roll and
    joint ranges). It also retargets every take onto the rig and evaluates the skinned mesh
    at 20 Hz (joint pinching, hard-seam slide, arms in torso, boots in floor), and compares
    proportions. Output: `docs/tech/model-body-gap-measurements.md` (generated) and
    `body_gap.json`.
  - **Findings and rebuild spec:** `docs/tech/model-body-gap.md`. In order:
    1. Shoulders: no clavicle, joints 3 cm inside the torso and 24 % too narrow; arms inside
       the torso in every take, 6 cm typical.
    2. Elbow: 0 rings within 8 cm and no blend (folds to 17 %); knee: 2 rings (25 %).
    3. Torso: 4 rings, no blend between Hips, Spine and Chest.
    4. No forearm twist bone; the solver drops 20–80° of roll.
    5. Rigid foot; planted feet are on the ball about 10 % of the time.
    6. Mitten hands.
    7. Knee 8 cm too low, hip joints 45 % too wide.
  - **Review overlay:** `MocapReferenceOverlay` draws the captured skeleton (green) and
    model-to-real joint lines (red) in review mode, with a per-frame readout. M or the "Mocap
    skeleton" checkbox toggles it. The data is in `game/render/mocap_reference/<clip>.json`,
    written by `body_gap.py` per output frame.
  - **New clip:** `mocap_cross_r` (E4 cross right, the performer's own timing, 1.25 s), review
    only. `retarget.MocapClip` gained `retime=False` with `span`, and `solve_frame()`.
    `extract_joints` now keeps the wrist bar markers (used for twist). `roundhouse_right.json`
    was re-extracted; `mocap_light_1` is unchanged apart from the extra keys.
  - Tests: `test_mocap_overlay_lines_the_captured_skeleton_up_with_the_model`,
    `test_mocap_cross_is_a_review_clip_that_punches_forward`. Suite 175/175.
  - **Next:** the model rebuild to the spec, together with T-037's garments.
- 2026-11-29: Human approved closeout. The analysis report, overlay and review clip are in main.
