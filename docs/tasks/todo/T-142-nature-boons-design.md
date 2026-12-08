# T-142: Design the first nature boons

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-142-nature-boons-design`
- **Depends on:** T-141

## Goal

Decision 59 makes natures the build layer: room rewards attach nature effects to your attack,
tool, dash and jutsu. Design a first small set for the human to approve. Design only; no game
code.

## May touch

- `docs/design/02-progression.md` (as a proposal section) and `docs/decisions.md` (a PROPOSED
  row)
- This ticket and `docs/tasks/README.md`
- New implementation tickets in `docs/tasks/todo/` once the human approves a set

## Done when

- [ ] A proposed list for Fire, Water and Lightning: one boon per slot (attack, tool, dash,
      jutsu) per nature, twelve at most.
- [ ] Every boon changes how you play, not a stat (the seal-scroll rule in `02`).
- [ ] Every boon uses rules that already exist: stacks, hit classes, chakra flow, crowd
      control. Anything needing a new system is flagged.
- [ ] The proposal says how boons relate to the woven enhancement: replace it, sit on top of
      it, or be unlocked by it.
- [ ] The proposal says whether a run is one nature (as now) or can mix them.
- [ ] Human approves, revises or rejects the set.

## Notes

- Start small: it is fine to propose building only one nature's four boons first.
