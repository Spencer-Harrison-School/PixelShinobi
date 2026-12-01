# T-041: Motion-capture pilot: light_1 from a real roundhouse kick

- **Owner:** claude
- **Status:** cancelled
- **Branch:** `claude/T-041-mocap-kick-pilot`
- **Depends on:** T-038

## Goal

Find out whether real motion capture raises the quality ceiling over hand-keyed poses. Take
the human's ACCAD martial arts captures (C3D marker files, kept untracked in `poses/` at the
repo root) and solve one kick onto the Shinobi skeleton. Then build a stylised light_1 variant
from its key poses, with anime timing kept, and compare it with the current hand-keyed light_1.
Agreed with the human on 2026-11-28.

## May touch

- `art/characters/shinobi/` (a new `mocap/` folder: C3D reader, solver, extracted key poses;
  the build gets a new clip)
- `game/actors/player/model/shinobi_mage.glb` (re-export only)
- `game/render/` (adding the variant to the lab's move list, if needed)
- `game/tests/actors/`
- `docs/tasks/in-progress/T-041-mocap-kick-pilot.md`, `docs/tasks/README.md`

## Done when

- [x] The licence and attribution terms for the ACCAD data are checked and recorded here.
- [x] A reproducible script reads the C3D file and solves a skeleton pose per frame.
- [ ] A clip `mocap_light_1` exists in the GLB, built from the capture's key poses, with feet
      grounded and a measured contact frame. It's playable in the lab next to light_1.
- [ ] The human compares them and decides whether to use mocap for the other moves.
- [x] Headless import and the full GUT suite pass.

## Notes

- The raw C3D files are not committed (source data, kept outside `game/`). Only the derived
  key poses are, if the licence allows.
- 2026-11-28 (claude):
  - **Licence:** ACCAD's Open Motion Project data is CC BY 3.0 (per
    https://accad.osu.edu/research/motion-lab/system-data). Commercial use is fine with credit to
    "ACCAD Open Motion Project, The Ohio State University". The credit is in
    `art/characters/shinobi/mocap/README.md`, in the joints JSON and in the build script, and must
    reach the game's credits.
  - **Pipeline** (`art/characters/shinobi/mocap/`): `c3d_reader.py` (the ACCAD files are DEC
    format, 120 Hz, Vicon Plug-in-Gait markers), `extract_joints.py` (joint centres; mirrored,
    because the rig's `_L` bones sit on its anatomical right) and `retarget.py`. The retarget:
    torso orientation comes from the marker frames, limbs swing onto the captured directions
    (rig proportions kept), and the root is lowered so the lower ankle stands at rest height.
  - **Retiming:** the capture's beats (lift, chamber, extension, end of hold, retraction,
    set-down) are detected from the kicking ankle. A monotone time warp maps them to light_1's
    beats (contact at 0.34, hold to 0.43, retraction by 0.6, landing by 0.86) over 0.75 s. The
    raw capture spans about 1.4 s.
  - **Result:** `mocap_light_1` is in the GLB. Bone directions match the capture exactly (dot
    product 1.0). The support foot stays on the floor and slides at most about 5 cm. The kick
    goes to head height (about 1.5 m) straight ahead. Viewable in the lab's review mode (T-040)
    next to light_1. Test: `test_mocap_roundhouse_keeps_the_support_foot_planted_and_kicks_high_forward`.
    Suite 168/168.
  - **Not yet:** it starts and ends in the performer's fighting stance, not the rig's neutral
    pose, and the performer steps through. It needs blending into light_2 before it can replace
    light_1 in the chain. The kick is head height, so check that it connects with the dummy.
    Stylisation is timing only so far. Pose exaggeration and smears are next if the human likes
    the base motion.
- 2026-11-29 (claude), board tidy: the clip box stays unticked on purpose. `mocap_light_1` is in
  the GLB and playable in review mode, but there's no measured contact frame against the dummy
  yet, and it doesn't blend into light_2.
- 2026-11-29 (claude, T-067): judge the mocap clip by section 9 of [`docs/tech/combat-animation-principles.md`](../../tech/combat-animation-principles.md) at game zoom (pose strength, overlap, readability), not by how closely it matches the performer. See section 11.
- 2026-11-29 (claude, T-077): still waiting on the human's comparison. Use Shader Lab review
  mode (F2) for `mocap_light_1` next to `light_1`.

- 2026-11-30 (claude, board): cancelled by the human. Mocap is not being pursued for the chain; `mocap_light_1` stays in the GLB as a reference clip only.
