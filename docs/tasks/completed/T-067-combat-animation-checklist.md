# T-067: Combat animation principles and review checklist

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-067-combat-animation-checklist`
- **Depends on:** none

## Goal

Write down the animation rules every agent checks its work against, so that generated, keyed
and mocap clips are all judged the same way. The core idea from the Dreamscaper talk: combat
animation quality is not fidelity. Strong poses, clear anticipation, explosive execution,
follow-through and instant enemy feedback beat detail, especially at our distant camera.

## May touch

- `docs/tech/combat-animation-principles.md` (new)
- `docs/tasks/todo/T-038-*.md`, `T-041-*.md`, `T-059-*.md` to `T-066-*.md` (link the checklist only)
- `docs/tasks/todo/T-067-combat-animation-checklist.md`, `docs/tasks/README.md`

## Done when

- [x] `docs/tech/combat-animation-principles.md` covers the following, paraphrased and adapted
      to Pixel Mages, not copied from the talk:
  - The six principles that matter most here: anticipation, follow-through, secondary and
    overlapping action, slow in and slow out, exaggeration, and strong poses.
  - The 12 principles in general.
- [x] A review checklist with pass or fail checks:
  - the strike reads from one frame
  - it reads at game zoom and with effects on
  - no synchronised limbs
  - arcs
  - a weight shift that matches the strength
  - the forward step supports the travel
  - the end pose fits the next combo move
  - the style is recognisable (Wind Step's wide kicking arcs against Gentle Palm's compact
    palms and circular arms)
- [x] Where to spend effort: anticipation, impact pose, follow-through and enemy reactions come
      first. Returning to idle and finger detail rarely show and come last.
- [x] Reference attacks: pick one baseline light and one baseline heavy, and tune every other
      move against them (for example, more damage costs more startup). Don't fix frame counts
      too early.
- [x] How review mode (T-040) supports the checklist: single-frame silhouette checks, game-zoom
      checks, onion skins for arcs.
- [x] Linked from T-038, T-041 and T-059. The mocap decision (T-041) is judged on pose
      strength at game zoom, not accuracy.

## Notes

- 2026-11-29 (claude): Wrote `docs/tech/combat-animation-principles.md`. It covers:
  - The pixel budget at game zoom: ortho 18 over 360 px, so about 5 cm per pixel and a
    character about 30–36 px tall. Motion under about 2 px can't be seen.
  - How strike phases map to `TaijutsuMove` fields.
  - The six key principles, with anticipation examples for our own moves.
  - A locomotion section for T-059 and where to spend effort.
  - Reference attacks: `light_1` and `charged_heavy` with their real timings. The rule that
    player attacks start faster than enemies (grunt telegraph 0.6 s against our slowest
    startup 0.416 s) is checked against the data.
  - A pass or fail checklist, the review-mode steps (F2, Space, ←/→, O, M, F1), and how to
    judge mocap.
  - Paraphrased; no passages copied from the talk.
- The file list now includes T-038 and T-041. The done criteria required linking them but the
  list had left them out.
- Linked from T-038, T-041, T-059, T-062 and T-063. Docs only, so no tests are needed.
- Needs review by another agent, then the human's read-through.
- 2026-11-29: Human approved closeout. Ported the principles and cross-references from 0049a64.
- 2026-11-29: Independent review of the ported document and cross-references passed.
