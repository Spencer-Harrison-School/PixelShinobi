# Chibi slime foundation (T-128)

Run `./art/characters/slime/launch.ps1` for arena play. Run with `-Lab`, then select “Slimes · jelly and motion” in Mode. The Slime locomotion checkbox blends between movement and idle. Existing playback pause and speed controls apply to the preview. H hides panels for orbit control. The native follow camera and right-stick orbit remain configured by each scene.

Run with `-Capture` to reproduce the six PNGs and geometry/clock checks using the existing Shader Lab and arena scenes. GODOT must point to the Godot 4.7 console executable.

## Editable source

`game/actors/enemies/slime/slime_visual.gd` generates a reshaped SphereMesh at runtime. Each shell has 1,274 vertices and 2,400 triangles. Positions are flattened analytically and normals use the inverse derivative of that shape transform. Geometry bounds come from the generated vertex arrays. Motion uses Node3D transforms, so rendering updates normals and bounds with the body transform.

Green, red and blue SlimeVisualProfile resources in `game/data/enemies/slime/` supply color, opacity, dimensions, mesh density and motion tuning. Each scene shares the Slime adapter and visual builder. Eyes, mouth and opaque core are attached to the deforming body. Contact shadow remains on the actor's ground root during reactions.

The shell shader uses translucent alpha, stronger edge opacity, a broad highlight and banded direct lighting. It is a stylized jelly approximation. Overlap and reverse-angle captures show the transparent shell behavior. The renderer sorts transparent shells per object, so intersecting slimes can produce ordering changes. The opaque inner core also limits how much background is visible through the center. Extensive transparency stress testing remains art review work.

`Slime` inherits the existing Grunt combat and status pipeline. It hides primitive body/arms, installs the procedural visual, and advances deformation with the same local clock used by enemy AI. T-129 replaces the lunge with the low swipe described below. T-130 adds the player jump. Movement preserves body-scale volume, adds forward extension and delayed tilt, and blends amplitude toward rest when velocity falls.

## Verification

`capture-final.log` records valid unit normals, volume-preserving scale, Lab pause, local hit stop, actual arena slime spawning and damage. Captures cover front, angled and overlapping views, then arena play and a hit reaction. Import succeeded. Rendering reports the existing stencil/ghost-trail warning.

The full GUT run passed 596 of 598 tests. The two failures are in `test_enemy_telegraphs.gd` and `test_shared_movement.gd`, which explicitly require a SparringPartner humanoid in the arena. The human requested leaving those tests unchanged. Their failures are recorded in tests.log. The remaining tests passed before the final preview isolation and collider tuning; final scene capture checks passed after those changes.

The 2,400-triangle shell keeps geometry cost small, while alpha overdraw and multiple face/core meshes remain the main scaling costs. No GPU frame-time benchmark has been recorded. Human review should judge animation feel, transparent overlap and readability during a busy encounter.


## Low swipe (T-129)

In the Lab slime mode, enable Slime low swipe to inspect windup, active sweep and recovery on all three colors. Playback pause and speed apply. Arena slimes use the same phase sampler and data fields. Run `./art/characters/slime/launch.ps1 -SwipeCapture` for focused checks and the six swipe_evidence PNGs.

The body compresses while a continuous lobe extends sideways, sweeps across the front at low height, overshoots, retracts and settles. Vertex deformation uses the existing mesh, with normals reconstructed from deformed surface tangents and expanded cull bounds. The rounded cap keeps a continuous surface. Eyes and core remain attached to the main body. The ground warning shows the full arm-expanded sector, while a brighter line follows the active angle. It uses the existing sweep warning audio.

Each slime has 0.7 seconds windup, 0.28 seconds active sweep and 0.8 seconds recovery. The human requested 30% more range, so tip radius is 2.34m (from 1.8m) and attack trigger distance is 2.47m (from 1.9m). The inherited lunge distance is zero. EnemyDef resources supply attack timing, inner radius, tip radius, half angle, arm thickness and target radius. Damage checks the sector swept since the previous physics sample and can hit the player once per attack. Warning geometry uses arm thickness, while target radius inflates collision checks to account for the victim's body.

### Jump contract for T-130

A positive EnemyDef.attack_clearance_height opts into height-based avoidance. Slime presets use 0.65m. A victim's `get_jump_height() -> float` supplies its logical foot clearance above the ground. A value at or above the threshold clears the swipe. A victim without that method is treated as grounded. The outgoing Hit dictionary includes `clearance_height` for downstream feedback. Existing is_invulnerable() behavior remains applicable. T-130 should consume this contract and provide actual player takeoff/air/landing behavior.

### Swipe verification

swipe-verified.log records passing swept-geometry and real-actor checks for locked direction, local hit stop, one hit per attack, clearance threshold, whiff, stun interruption, death cleanup, target entering the active arc, independent simultaneous attackers and invulnerability. Stun enters through normal Hit status delivery. The clearance check uses a test victim that implements the future jump hook, so actual player jumping remains T-130 work.

The existing enemy-reaction GUT subset passed 6/6 tests. T-128's full suite result remains documented above, including the two preserved humanoid assumptions. The existing ghost-trail stencil warning persists. Independent review checked shared shape/timing, cancellation, normals and bounds. Human animation review is pending.
