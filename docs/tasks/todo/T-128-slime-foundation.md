# T-128: Chibi slime body, jelly material and locomotion

- **Owner:** codex
- **Status:** todo
- **Branch:** codex/T-128-slime-foundation
- **Depends on:** none

## Goal

Create a cute procedural slime enemy with translucent green, red and blue presets, smooth volume-preserving squash and stretch, readable eyes and a grounded shadow. Establish the shared visual foundation for replacing humanoid arena enemies.

## May touch

- This ticket and docs/tasks/README.md
- art/characters/slime/**
- game/actors/enemies/slime/**
- game/core/data/slime_visual_profile.gd and its .uid
- game/data/enemies/slime/**
- game/render/shaders/slime/**
- game/render/shader_lab_controller.gd
- game/render/shader_lab.tscn
- game/rooms/encounter_director.gd

## Done when

- [ ] One smooth procedural body with a rounded chibi silhouette and flattened base; editable source and reproducible generation.
- [ ] Green, red and blue Resource presets share mesh and material logic; eyes remain readable at gameplay scale.
- [ ] See-through colored jelly surface, broad highlights and controlled edge opacity suit the ink/pixel rendering; inspect overlap and sorting with several slimes while orbiting the camera.
- [ ] Locomotion smoothly blends compression, forward stretch and settling wobble, with approximate volume preservation and grounded contact. It responds to movement speed and stops without snapping.
- [ ] Main deformation follows the actor clock and supports pause, hit stop and interruptions; shader wobble stays subordinate.
- [ ] Reuse existing health, status, hit reaction and encounter behavior through an adapter; green slime is the first arena replacement, all three variants can be compared in the Shader Lab.
- [ ] Visual deformation has correct normals and sufficient bounds; gameplay collision stays stable.
- [ ] Import, appropriate existing tests, Shader Lab and arena checks pass. Record multiple camera angles, overlap captures, performance observations and any rendering limitations.
- [ ] Another agent reviews before human merge.

## Notes

Start with the green body and locomotion. Use a procedural mesh and controlled deformation, with shared foundations for future attack blend shapes. Inspect existing enemy contracts before choosing inheritance or composition. Tune geometry, palette, opacity and motion through exported Resource fields. The follow camera and right-stick orbit are the approved camera direction. No standalone scenes. Source assets belong under art/, exported runtime assets under game/.
