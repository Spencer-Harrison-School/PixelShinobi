# T-129: Slime low swipe and directional telegraph

- **Owner:** codex
- **Status:** done
- **Branch:** codex/T-129-slime-low-swipe
- **Depends on:** T-128

## Goal

Give the slime one readable low sweeping attack, smoothly blending body anticipation, an extending rounded arm, active sweep and recovery. Connect its low attack height to the player jump once T-130 lands.

## May touch

- This ticket and docs/tasks/README.md
- art/characters/slime/**
- game/actors/enemies/slime/**
- game/data/enemies/slime/**
- game/core/data/slime_visual_profile.gd and its .uid
- game/core/data/enemy_def.gd and its .uid
- game/render/shaders/slime/**
- game/render/shader_lab_controller.gd
- game/rooms/encounter_director.gd

## Done when

- [x] Plant/compress, directional bulge, low arm sweep, overshoot and settle read from silhouette at game zoom.
- [x] Direction commits during the telegraph; damage uses the same attack clock and authored active window as the visible swipe.
- [x] The ground reach cue matches the damaging area and timing. Tint reinforces the pose while preserving slime color identity.
- [x] Sweeping volume follows the authored arc, hits each victim once per attack, and cancels safely on interruption or death.
- [x] Export attack clearance/height data compatible with T-130; document the shared contract before either ticket edits shared files.
- [x] Review hit, whiff, interrupted windup, recovery, player crossing the arc and repeated attackers in the Lab and arena.
- [x] Record replayable evidence and run relevant checks; another agent reviews before human merge.

## Notes

Use a small set of authored deformations on T-128 geometry. Reuse the combat Hit and status pipeline and existing telegraph machinery where behavior fits. Keep numbers in Resources. Coordinate shared-file edits with T-130; animation and hit volume must agree under hit stop.

## Start

Human approved the T-128 appearance and requested T-129. Work branches from reviewed slime foundation commit 7dce54f. T-128 remains awaiting merge.

## Outcome

Implemented continuous body-to-arm vertex deformation, deformed-surface normal reconstruction, expanded cull bounds, compression/windup, committed 132 degree sweep, overshoot/retraction and recovery. Actor remains planted. Shared phase sampling drives both the animation and warning. Ground sector includes arm thickness, and damage uses the frame-to-frame swept sector with target-body radius inflation. Each attack can strike the player once. Existing sweep audio supplies the cue.

Human steering requested 30% more range. All three definitions use 2.34m tip reach and 2.47m trigger distance, with corresponding animation and warning changes. Shared EnemyDef height contract is documented in art/characters/slime/README.md for T-130. No player jump is implemented in this ticket.

Import and focused live checks passed for direction lock, pause/hit stop, one hit, clearance, whiff, delivered stun, death, crossing the active arc, multiple attackers and invulnerability. Lab captures cover windup, sweep start/middle/end and recovery, followed by an arena recovery capture. Existing enemy reaction tests passed 6/6. T-128's two preserved humanoid-assumption test failures remain documented; no existing test was edited.

Independent reviewer review_swipe identified warning-edge and early-extension mismatches, both fixed before final verification. Clearance now requires a positive threshold. Final art refinement rounds the extended cap. Source and commands are in art/characters/slime/. Human review and merge pending.

## Human approval and merge

2026-12-08: Human reviewed the playable slime/jump sequence, said "good commit and merge to main", and authorized merging T-128 through T-130. Independent reviews passed. The two preserved humanoid-arena test assumptions remain recorded as accepted verification limitations. Controller hardware testing remains pending.
