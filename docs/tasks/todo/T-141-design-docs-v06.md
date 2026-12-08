# T-141: Design docs v0.6: fixed camera, one moveset, tools on B

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-141-design-docs-v06`
- **Depends on:** T-136

## Goal

Bring the locked design docs in line with the decisions the human has made since v0.5, so
agents stop reading a design that is no longer the game.

## May touch

- `docs/design/00-pitch-and-pillars.md`, `docs/design/01-combat-and-magic.md`,
  `docs/design/02-progression.md`
- `docs/decisions.md` (one row recording v0.6), `AGENTS.md` (only if a project fact changes)
- This ticket and `docs/tasks/README.md`

## Done when

- [ ] Pitch sentence and pillar 4 describe one moveset, a tool and a nature (decision 59).
- [ ] `01` §1 controls: Y unbound, LT unused. §2: Gentle Palm only. §3: tools as a B action
      for ranged tagging; giant shuriken and the wire marked dormant (decision 51).
- [ ] `01` and `02` describe natures as the build layer, pointing at T-142 for the list.
- [ ] Camera text matches decision 58.
- [ ] Decisions 44 to 60 are each either folded in or listed as still open. Render style and
      the jump are listed as open unless the human has decided them by then.
- [ ] The docs are marked v0.6 and the board's "Design:" line is updated.

## Notes

- Weaving stays as written. Decision 59 defers the question of whether a 30 s enhancement
  re-weave suits fast combos until the cut-down game can be played.
