# T-067: Combat animation principles and review checklist

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-067-combat-animation-checklist`
- **Depends on:** none

## Goal

Write down the animation rules every agent checks its work against, so that generated, keyed
and mocap clips are all judged the same way. The core idea from the Dreamscaper talk: combat
animation quality is not fidelity. Strong poses, clear anticipation, explosive execution,
follow-through and instant enemy feedback beat detail, especially at our distant camera.

## May touch

- `docs/tech/combat-animation-principles.md` (new)
- `docs/tasks/todo/T-059-*.md` to `T-066-*.md` (link the checklist only)
- `docs/tasks/todo/T-067-combat-animation-checklist.md`, `docs/tasks/README.md`

## Done when

- [ ] `docs/tech/combat-animation-principles.md` covers the following, paraphrased and adapted
      to Pixel Mages, not copied from the talk:
  - The six principles that matter most here: anticipation, follow-through, secondary and
    overlapping action, slow in and slow out, exaggeration, and strong poses.
  - The 12 principles in general.
- [ ] A review checklist with pass or fail checks:
  - the strike reads from one frame
  - it reads at game zoom and with effects on
  - no synchronised limbs
  - arcs
  - a weight shift that matches the strength
  - the forward step supports the travel
  - the end pose fits the next combo move
  - the style is recognisable (Wind Step's wide kicking arcs against Gentle Palm's compact
    palms and circular arms)
- [ ] Where to spend effort: anticipation, impact pose, follow-through and enemy reactions come
      first. Returning to idle and finger detail rarely show and come last.
- [ ] Reference attacks: pick one baseline light and one baseline heavy, and tune every other
      move against them (for example, more damage costs more startup). Don't fix frame counts
      too early.
- [ ] How review mode (T-040) supports the checklist: single-frame silhouette checks, game-zoom
      checks, onion skins for arcs.
- [ ] Linked from T-038, T-041 and T-059. The mocap decision (T-041) is judged on pose
      strength at game zoom, not accuracy.
