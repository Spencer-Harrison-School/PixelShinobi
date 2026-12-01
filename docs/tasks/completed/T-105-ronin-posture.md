# T-105: Ronin posture and a sleeker silhouette

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-105-ronin-posture`
- **Depends on:** none

## Goal

The human noticed the Ronin reads hunched in side view: the upper back rounds and the head and
shoulders sit forward. The reference stands tall with the chest out and the shoulders drawn back.
Fix the stance so the side silhouette matches the reference's spine line.

Added by the human (2026-11-30): in the same pass make him less poofy and sleeker, like the
reference: sleeker (narrower) shoulder armour, the waist wrap higher on the body (ours sat at the
hips, so the robes read as a skirt), and a slimmer lower robe and trouser silhouette.

## May touch

- `art/characters/ronin_shinobi/` (body, garments, armour fit, rig, export scripts)
- `game/actors/player/model/` (re-export only; see the board's shared-file rules)
- `game/render/mocap_reference/` (refreshed by the export)
- `game/actors/tools/rig/` (T-095 carry offsets follow the new body)
- `game/tests/`
- `docs/tasks/`

## Done when

- [x] Side view (`review/D0_side.png` style) shows a straight upper back, lifted chest and
  shoulders back, matching the reference's spine line.
- [x] Sleeker shoulder armour, waist wrap raised to just under the ribs, slimmer robe skirts.
- [x] Every clip still plays cleanly (no new clipping of arms through the chest, scarf or
  pauldrons); cloth chains still settle.
- [x] T-095 carry spots on the back still sit on the body.
- [x] Checked in the Shader Lab and the arena; tests pass.

## Notes

- 2026-11-30 (claude, first look): the skeleton's Hips, Spine, Chest, Neck and Head rest straight
  up in the exported GLB, and the idle clip only adds a 1.5° chest bob, so the hunch comes from
  the model itself: the body sculpt and how the hood, scarf and pauldrons sit. Options: (a) fix the
  rest shape in the build (body and garment fit), or (b) a posture layer in the export that tilts
  Chest and Neck back and retracts the clavicles in every clip. (a) is the real fix; (b) is
  cheaper but leaves the rest pose hunched.
- 2026-11-30 (claude): ready for review.
  - **The hunch was mostly the review pose.** `compare.reference_stance` leaned the figure
    forward (Spine 4°, Chest 4°, Neck 6°, "head carried forward"); removed. The model itself now
    gets a rest-pose posture (`build.py` `POSTURE`, `CLAVICLE_BACK`): chest opened 3° back, neck
    2° and head 1° forward to keep the head over the shoulders, clavicles 5° back. It is baked
    after the build like the leg stretch (skinned meshes take the deformation, then the pose
    becomes the rest pose), so garments, armour and cloth bones all follow, and every clip
    inherits it. A stronger lean-back (Chest -5°, clavicles 8°) put the upper body behind the
    legs in side view; this is the balance that matched the sheet.
  - **Waist:** `parts.WAIST_LIFT` = 0.145 m (pre-stretch) raises the obi, rope, knot, tassels and
    the top of every skirt panel; hems stay put. The sash now sits just under the ribs (about 1.13
    to 1.20 m in game, was 1.0 to 1.06); the chest straps cross higher and end in the sash; the
    coat opening is narrowest at the sash.
  - **Sleeker:** `parts.SKIRT_FLARE` = 0.6 scales the robe gores' flare (panels start narrower at
    the raised waist); shoulder lames radius 0.09 (was 0.1) with less tier growth and flare and a
    shallower front (1.1, was 1.18), quilted pad slimmer; kimono outer sleeves slimmer (0.072 +
    0.038 v, bag 0.06; was 0.078 + 0.06 v, bag 0.085).
  - Rest fit (`build.py -- --fit-rest`) against main: unchanged except mid robe vs body 75 -> 73
    and shoulder plates vs outer sleeves 16 -> 0 crossings; sleeves vs ribs 43 -> 49.
  - Silhouette overlap vs the sheet: front 0.636 -> 0.655, back 0.631 -> 0.637, side 0.694 ->
    0.681 (the old side score was helped by the forward lean the sheet doesn't have).
  - T-095 carry spots moved with the sash: kunai holster tucked under the sash on the right hip,
    shuriken pouch and ninjato saya at the new sash height.
  - A trial with less forward clearance on the front coat panels put `over_robe_01` inside the
    thigh capsule (cloth test failed); reverted.
  - For the human to judge: the pauldrons now sit inside the coat's shoulders, so in front views
    the outer sleeves read more than the armour does. If the armour should be the outermost
    shoulder shape (as on the sheet), the next step is a narrower coat shoulder.
  - Checked in the Shader Lab (tool rig captures, all tools) and the arena; 351/351 tests.
- 2026-11-30: the human merged it to main (asked in conversation).
