# T-128: Chibi slime body, jelly material and locomotion

- **Owner:** codex
- **Status:** done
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
- game/rooms/arena_main.tscn (human approved scope addition)

## Done when

- [x] One smooth procedural body with a rounded chibi silhouette and flattened base; editable source and reproducible generation.
- [x] Green, red and blue Resource presets share mesh and material logic; eyes remain readable at gameplay scale.
- [x] See-through colored jelly surface, broad highlights and controlled edge opacity suit the ink/pixel rendering; inspect overlap and sorting with several slimes while orbiting the camera.
- [x] Locomotion smoothly blends compression, forward stretch and settling wobble, with approximate volume preservation and grounded contact. It responds to movement speed and stops without snapping.
- [x] Main deformation follows the actor clock and supports pause, hit stop and interruptions; shader wobble stays subordinate.
- [x] Reuse existing health, status, hit reaction and encounter behavior through an adapter; green slime is the first arena replacement, all three variants can be compared in the Shader Lab.
- [x] Visual deformation has correct normals and sufficient bounds; gameplay collision stays stable.
- [ ] Import, appropriate existing tests, Shader Lab and arena checks pass. Record multiple camera angles, overlap captures, performance observations and any rendering limitations.
- [x] Another agent reviews before human merge.

## Notes

Start with the green body and locomotion. Use a procedural mesh and controlled deformation, with shared foundations for future attack blend shapes. Inspect existing enemy contracts before choosing inheritance or composition. Tune geometry, palette, opacity and motion through exported Resource fields. The follow camera and right-stick orbit are the approved camera direction. No standalone scenes. Source assets belong under art/, exported runtime assets under game/.

## Verification scope

Human declined changing existing tests that require humanoid arena enemies. Preserve those files and report the resulting expectation failures. Arena scope addition was explicitly approved.

## Outcome

Procedural 2,400-triangle jelly shell, green/red/blue presets, face and core, grounded shadow, volume-preserving movement and actor-clock hit-stop support implemented. Added a native Shader Lab mode with locomotion toggle and playback pause/speed. Arena EnemyDef selects green slimes through data. Capsule radius is 0.6m with 1.2m height, independently stable during deformation. Existing lunge attacks remain pending T-129.

Import and final scene checks passed. Evidence includes front/angle/overlap/reverse captures plus live arena and reaction. Checked normals and scale-volume invariants. Rendering retains the existing stencil warning. Alpha shells can sort imperfectly at intersections; no formal frame-time benchmark recorded. Full GUT run 596/598, with two tests hard-coded to require humanoid arena enemies. Human explicitly declined test changes. Test-pass acceptance remains unchecked and documented for review.

Independent review caught leaked Ronin attack effects in the slime Lab mode and the inherited collider mismatch. Both corrected and captures regenerated. Source and reproduction notes in art/characters/slime/README.md. Human art review and merge pending.

## Human approval and merge

2026-12-08: Human reviewed the playable slime/jump sequence, said "good commit and merge to main", and authorized merging T-128 through T-130. Independent reviews passed. The two preserved humanoid-arena test assumptions remain recorded as accepted verification limitations. Controller hardware testing remains pending.
