# T-018: Rig + placeholder animations for the Shinobi Mage

- **Owner:** codex
- **Status:** review
- **Branch:** `codex/T-018-shinobi-rig`
- **Depends on:** none (the model is on `main`)

## Goal

Rig `shinobi_mage.glb` and author a minimal placeholder animation set for milestone 1
(Wind Step):
- idle, run, dash;
- light 1, light 2, light 3 (finisher), the light-light-heavy launcher, the light-heavy guard
  break, a charged heavy, a dash strike;
- weave loop (hand signs), twin weave loop, cast release;
- hit, death.

## May touch

- `art/characters/shinobi/` (rig and animation sources, build scripts)
- `game/actors/player/model/shinobi_mage.glb` (re-export)

## Done when

- [x] A humanoid armature, with extra bones for the scarf tails and the poncho front and back,
      so they can swing.
- [x] Everything above exported as named animations in the GLB. It stays reproducible from
      scripts or a `.blend` in `art/`.
- [x] The material slot names are unchanged (nature colors depend on them).
- [x] Import checked in Godot; `shinobi_preview.tscn` can play each animation.

## Notes

- 2026-11-27: Started isolated branch/worktree `codex/T-018-shinobi-rig` from main
  `2d4655a`. Building a reproducible Blender armature and animation pipeline on top of
  the existing cleaned source geometry; material names and the feet origin stay stable.
- Added `rig_and_animate.py`, deterministic normalized skin weights, a 29-bone humanoid
  armature (including three scarf chains and two poncho controls), and all 15 named clips.
  The four looping clips use Godot's source naming convention and import with loop flags.
  `animation_manifest.json` records clip names and durations; the existing material names
  are unchanged. Animation remains in place for gameplay-owned movement.
- `ANIMATIONS.md` documents rebuilds, animation names and preview/validation commands.
  `preview_animations.gd` wraps the existing preview scene with an animation dropdown;
  no changes outside the ticket's allowed model path were needed. Captured and inspected
  every clip in `art/characters/shinobi/animation_contact_sheet.png`.
- Blender 5.3 rebuild produced a byte-identical GLB. Godot 4.7.2 import and validation
  passed for all clips, 29 bones, 12 material names, finite sampled transforms and loop
  seams. Shared GUT smoke/controller regression tests also passed. Placeholder cloth
  follow-through is authored animation; there is no cloth simulation or finger rig.
- Ready for independent review. Not merged into main.
