# Chibi slime foundation (T-128)

Run `./art/characters/slime/launch.ps1` for arena play. Run with `-Lab`, then select “Slimes · jelly and motion” in Mode. The Slime locomotion checkbox blends between movement and idle. Existing playback pause and speed controls apply to the preview. H hides panels for orbit control. The native follow camera and right-stick orbit remain configured by each scene.

Run with `-Capture` to reproduce the six PNGs and geometry/clock checks using the existing Shader Lab and arena scenes. GODOT must point to the Godot 4.7 console executable.

## Editable source

`game/actors/enemies/slime/slime_visual.gd` generates a reshaped SphereMesh at runtime. Each shell has 1,274 vertices and 2,400 triangles. Positions are flattened analytically and normals use the inverse derivative of that shape transform. Geometry bounds come from the generated vertex arrays. Motion uses Node3D transforms, so rendering updates normals and bounds with the body transform.

Green, red and blue SlimeVisualProfile resources in `game/data/enemies/slime/` supply color, opacity, dimensions, mesh density and motion tuning. Each scene shares the Slime adapter and visual builder. Eyes, mouth and opaque core are attached to the deforming body. Contact shadow remains on the actor's ground root during reactions.

The shell shader uses translucent alpha, stronger edge opacity, a broad highlight and banded direct lighting. It is a stylized jelly approximation. Overlap and reverse-angle captures show the transparent shell behavior. The renderer sorts transparent shells per object, so intersecting slimes can produce ordering changes. The opaque inner core also limits how much background is visible through the center. Extensive transparency stress testing remains art review work.

`Slime` inherits the existing Grunt combat and status pipeline. It hides primitive body/arms, installs the procedural visual, and advances deformation with the same local clock used by enemy AI. Inherited lunge attacks remain the current gameplay. T-129 adds the low swipe, and T-130 adds the player jump. Movement preserves body-scale volume, adds forward extension and delayed tilt, and blends amplitude toward rest when velocity falls.

## Verification

`capture-final.log` records valid unit normals, volume-preserving scale, Lab pause, local hit stop, actual arena slime spawning and damage. Captures cover front, angled and overlapping views, then arena play and a hit reaction. Import succeeded. Rendering reports the existing stencil/ghost-trail warning.

The full GUT run passed 596 of 598 tests. The two failures are in `test_enemy_telegraphs.gd` and `test_shared_movement.gd`, which explicitly require a SparringPartner humanoid in the arena. The human requested leaving those tests unchanged. Their failures are recorded in tests.log. The remaining tests passed before the final preview isolation and collider tuning; final scene capture checks passed after those changes.

The 2,400-triangle shell keeps geometry cost small, while alpha overdraw and multiple face/core meshes remain the main scaling costs. No GPU frame-time benchmark has been recorded. Human review should judge animation feel, transparent overlap and readability during a busy encounter.
