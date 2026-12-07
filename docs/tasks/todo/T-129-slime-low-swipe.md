# T-129: Slime low swipe and directional telegraph

- **Owner:** codex
- **Status:** todo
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

- [ ] Plant/compress, directional bulge, low arm sweep, overshoot and settle read from silhouette at game zoom.
- [ ] Direction commits during the telegraph; damage uses the same attack clock and authored active window as the visible swipe.
- [ ] The ground reach cue matches the damaging area and timing. Tint reinforces the pose while preserving slime color identity.
- [ ] Sweeping volume follows the authored arc, hits each victim once per attack, and cancels safely on interruption or death.
- [ ] Export attack clearance/height data compatible with T-130; document the shared contract before either ticket edits shared files.
- [ ] Review hit, whiff, interrupted windup, recovery, player crossing the arc and repeated attackers in the Lab and arena.
- [ ] Record replayable evidence and run relevant checks; another agent reviews before human merge.

## Notes

Use a small set of authored deformations on T-128 geometry. Reuse the combat Hit and status pipeline and existing telegraph machinery where behavior fits. Keep numbers in Resources. Coordinate shared-file edits with T-130; animation and hit volume must agree under hit stop.
