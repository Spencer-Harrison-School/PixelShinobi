# T-041: Motion-capture pilot: light_1 from a real roundhouse kick

- **Owner:** claude
- **Status:** todo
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
- `docs/tasks/todo/T-041-mocap-kick-pilot.md`, `docs/tasks/README.md`

## Done when

- [ ] The licence and attribution terms for the ACCAD data are checked and recorded here.
- [ ] A reproducible script reads the C3D file and solves a skeleton pose per frame.
- [ ] A clip `mocap_light_1` exists in the GLB, built from the capture's key poses, with feet
      grounded and a measured contact frame. It's playable in the lab next to light_1.
- [ ] The human compares them and decides whether to use mocap for the other moves.
- [ ] Headless import and the full GUT suite pass.

## Notes

- The raw C3D files are not committed (source data, kept outside `game/`). Only the derived
  key poses are, if the licence allows.
