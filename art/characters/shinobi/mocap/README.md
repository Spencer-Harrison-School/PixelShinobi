# Motion capture for the Shinobi (T-041)

Real captured motion drives the body mechanics of some clips. The script then retimes it to
anime beats. The raw C3D captures are not committed: keep them in `poses/` at the repo root.

| File | What it does |
|---|---|
| `c3d_reader.py` | Reads C3D marker files (Intel or DEC). Standard library only. |
| `extract_joints.py` | C3D → joint centres JSON: metres, mirrored for the rig, aimed along -Y. |
| `retarget.py` | Solves the rig's bones from the joints, plants the support foot and retimes. Runs in Blender, from `rig_and_animate.py`. |
| `roundhouse_right.json` | Joints from `Male2MartialArtsKicks_c3d/G9 - roundhouse right.c3d`, aimed by `ankle_R`. Drives `mocap_light_1`. |
| `cross_right.json` | Joints from `Male2MartialArtsPunches_c3d/E4 - cross right.c3d`, aimed by `wrist_R`. Drives the review-only `mocap_cross_r` (performer's own timing, capture frames 48-198). |
| `body_gap.py` | T-045: runs every martial arts capture through the rig and mesh and measures what the model is missing. Writes `body_gap.json`, `docs/tech/model-body-gap-measurements.md` and the review overlay data in `game/render/mocap_reference/`. Takes about 5 minutes. |
| `body_gap.json` | Every number from the last `body_gap.py` run. |

To add a capture:

1. Run `blender --background --factory-startup --python art/characters/shinobi/mocap/extract_joints.py -- "<capture.c3d>" art/characters/shinobi/mocap/<name>.json ankle_R`.
2. Add a row to `MOCAP_CLIPS` in `rig_and_animate.py`, then rebuild the GLB. For a capture that
   isn't a kick, pass `{"retime": False, "span": (first, last)}` to play it at its own pace.
3. Run `body_gap.py` so the clip gets its captured skeleton in review mode:
   `blender --background --factory-startup --python art/characters/shinobi/mocap/body_gap.py -- poses`

## Credit

Motion capture data: **ACCAD Open Motion Project, The Ohio State University**, licensed under
[Creative Commons Attribution 3.0](https://creativecommons.org/licenses/by/3.0/). Source:
https://accad.osu.edu/research/motion-lab/system-data. The game's credits must keep this line.
