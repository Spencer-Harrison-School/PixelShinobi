# T-061: Eased hit stop and one time-dilation system

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-061-eased-hit-stop-and-time`
- **Depends on:** T-038

## Goal

Hit stop should ease in and out on an authored curve instead of stopping dead. The same
system should also drive the other slow-downs: heavy attack anticipation, the twin weave, a
future perfect dodge, big jutsu and elite kills. This comes from the Dreamscaper talk: they
froze only the attacker and target for about 115 ms (about 7 frames at 60 fps) on a curve,
while the camera, VFX and polish kept running.

## What we have now

- Hit stop freezes only the attacker and target, which matches the talk. It's a hard stop:
  light 0.055 s, heavy or finisher 0.09 s (`CombatFeedbackProfile`).
- The twin weave sets the global `Engine.time_scale` to 0.4, a separate mechanism that slows
  everything, the camera and VFX included.

## May touch

- `game/core/combat/` (a new local time-scale component, for example `TimeScaleChannel`;
  autoloads need a decision-log entry, so prefer a component or a node owned by the arena)
- `game/actors/player/`, `game/actors/enemies/`
- `game/render/combat_feedback_profile.gd`, `impact_feedback.gd`, `default_combat_feedback_profile.tres`
- `game/tests/`
- `docs/tasks/todo/T-061-eased-hit-stop-and-time-dilation.md`, `docs/tasks/README.md`

## Done when

- [ ] Each actor has a local time scale that its movement, AI timers, move timer and animation
      sampling all read. Hit stop sets it on the attacker and target only.
- [ ] Hit stop follows a `Curve` per strength (light, heavy, finisher, jutsu), with starting
      durations tuned with the human. The talk's reference is 115 ms for a strong hit. Keep
      lights short so fast chains don't stutter.
- [ ] Camera shake, VFX and UI keep running during hit stop.
- [ ] The twin weave's slow-down goes through the same system. It no longer uses
      `Engine.time_scale` unless the human wants a true global slow-down.
- [ ] Heavy-charge anticipation can request a short slow-down (data, off by default) to test.
- [ ] Every hook is exported data with an off switch, kept with the existing feedback toggles.
- [ ] Headless import and the full GUT suite pass, with tests for the curve and for stacking two
      requests at once.
