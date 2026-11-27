# T-018: Rig + placeholder animations for the Shinobi Mage

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-018-shinobi-rig`
- **Depends on:** T-015

## Goal

Rig `shinobi_mage.glb` and author a minimal placeholder animation set, so the grey box can show
real motion:
- idle, run, dash;
- jab 1, jab 2, finisher;
- weave (hands together, sign pose);
- hit, death.

## May touch

- `art/characters/shinobi/` (rig and animation sources, build scripts)
- `game/actors/player/model/shinobi_mage.glb` (re-export)

## Done when

- [ ] A humanoid armature, with extra bones for the scarf tails and the poncho front and back,
      so they can swing.
- [ ] Everything above exported as named animations in the GLB. It stays reproducible from
      scripts or a `.blend` in `art/`.
- [ ] The material slot names are unchanged (palettes and render materials depend on them).
- [ ] Import checked in Godot; `shinobi_preview.tscn` can play each animation.

## Notes
