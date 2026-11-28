# T-038: Animation and combat feel in the shader lab

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-038-animation-combat-feel`
- **Depends on:** T-036 (fluid combat in the shader lab)

## Goal

Improve how attacks look and feel, working in the live shader lab
(`tools/launch_shader_lab.ps1`). The specific changes are to be agreed with the human
before work starts.

## May touch

- `game/render/` (shader lab and shaders)
- `game/actors/`, `game/data/`
- `art/characters/shinobi/`
- `game/tests/`
- `docs/tasks/todo/T-038-animation-combat-feel.md`, `docs/tasks/README.md`

## Done when

To be refined with the human. Carried over from closed tickets, none verified yet:

- [ ] Actual-model lab and arena evidence reviewed at pixel scale (T-032 to T-035).
- [ ] Human visual and controller acceptance of free chaining, both animation libraries,
      melee exchanges and infusion (T-032 to T-035).
- [ ] Human review of cloth follow-through at gameplay zoom and in close-up (T-031).
- [ ] Polished locomotion, weaving, cast, dash, hit and death animations; contact, hit
      feedback and performance checks. Full list in
      [T-029](../completed/T-029-fluid-combat-animation.md).
- [ ] Headless import and the full GUT suite pass.

## Notes

- Generated-motion tooling is in `art/characters/shinobi/motion_generation/`. Full-body
  fitting and retargeting to the shinobi are still pending.
- 2026-11-28: Created during board cleanup.
