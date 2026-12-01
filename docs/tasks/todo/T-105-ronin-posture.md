# T-105: Ronin posture: chest up, shoulders back

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-105-ronin-posture`
- **Depends on:** none

## Goal

The human noticed the Ronin reads hunched in side view: the upper back rounds and the head and
shoulders sit forward. The reference stands tall with the chest out and the shoulders drawn back.
Fix the stance so the side silhouette matches the reference's spine line.

## May touch

- `art/characters/ronin_shinobi/` (body, garments, armour fit, rig, export scripts)
- `game/actors/player/model/` (re-export only; see the board's shared-file rules)
- `game/render/mocap_reference/` (refreshed by the export)
- `game/tests/`
- `docs/tasks/`

## Done when

- [ ] Side view (`review/D0_side.png` style) shows a straight upper back, lifted chest and
  shoulders back, matching the reference's spine line.
- [ ] Every clip still plays cleanly (no new clipping of arms through the chest, scarf or
  pauldrons); cloth chains still settle.
- [ ] T-095 carry spots on the back still sit on the body.
- [ ] Checked in the Shader Lab and the arena; tests pass.

## Notes

- 2026-11-30 (claude, first look): the skeleton's Hips, Spine, Chest, Neck and Head rest straight
  up in the exported GLB, and the idle clip only adds a 1.5° chest bob, so the hunch comes from
  the model itself: the body sculpt and how the hood, scarf and pauldrons sit. Options: (a) fix the
  rest shape in the build (body and garment fit), or (b) a posture layer in the export that tilts
  Chest and Neck back and retracts the clavicles in every clip. (a) is the real fix; (b) is
  cheaper but leaves the rest pose hunched.
