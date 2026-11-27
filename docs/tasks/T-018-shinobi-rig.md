# T-018: Rig + placeholder animations for the Shinobi Mage

- **Owner:** codex
- **Status:** todo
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

- [ ] A humanoid armature, with extra bones for the scarf tails and the poncho front and back,
      so they can swing.
- [ ] Everything above exported as named animations in the GLB. It stays reproducible from
      scripts or a `.blend` in `art/`.
- [ ] The material slot names are unchanged (nature colors depend on them).
- [ ] Import checked in Godot; `shinobi_preview.tscn` can play each animation.

## Notes
