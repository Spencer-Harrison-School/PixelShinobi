# T-046: Base body with the new skeleton (rig only)

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-046-base-body-rig`
- **Depends on:** T-045

## Goal

Build a plain human base body rigged with the skeleton from T-045's spec
(`docs/tech/model-body-gap.md`). That means collarbones, forearm twist bones, a thumb and finger
chain, toes, and human joint centres, with rings at every joint. The human is planning a
character redesign soon, so this is deliberately light. It is a rigged mannequin to build the
new character on and to check the bones work, not a finished model. No garments, no game
integration. Agreed with the human on 2026-11-28.

## May touch

- `art/characters/base_body/` (new: build script, GLB, preview renders)
- `docs/tasks/todo/T-046-base-body-rig.md`, `docs/tasks/README.md`

## Done when

- [x] A script builds the body mesh and the 30-bone skeleton reproducibly in Blender.
- [x] The body is skinned and bends cleanly in test poses: a punch with the collarbone, a fist,
      a deep knee bend, and rolling onto the ball of the foot.
- [x] Preview renders are shown to the human.

## Notes
- 2026-11-28 (claude):
  - `art/characters/base_body/build_base_body.py` (Blender, about 4 s) builds the whole thing:
    - A Skin-modifier mannequin grown from a joint graph, with a ring every 2.5 cm and subdivided
      once: 3,370 vertices.
    - A 30-bone skeleton: Root, Hips, Spine, Chest, Neck, Head, and per side Clavicle, UpperArm,
      Forearm, ForearmTwist, Hand, Thumb, Fingers1, Fingers2, Thigh, Shin, Foot and Toe.
    - Automatic heat weights; every vertex gets weights.
    - Exports `base_body.glb` (rest pose) and renders `previews/` (rest, cross, chamber, reach).
  - Human joint centres from T-045: knee at mid-leg, hip joints 17 cm apart, shoulder joints
    37 cm apart. Same axis and `_L` convention as the Shinobi rig, so the mocap retarget applies.
  - Known and left alone: the Skin modifier leaves small creases where branches meet, at the
    collar and the crotch. Smoothing them made holes, so it was reverted. The redesign replaces
    this mesh anyway.
- 2026-11-29: Human approved closeout. The checklist count was corrected to match the delivered 30-bone rig.
