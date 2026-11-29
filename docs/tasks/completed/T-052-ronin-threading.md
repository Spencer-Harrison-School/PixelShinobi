# T-052: Ronin Shinobi phase 4: threading and small details

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-052-ronin-threading`
- **Depends on:** T-050, T-051

## Goal

Build the close-up details at D3, each with a texture stand-in for the lower levels of detail: the braided rope and central knot, the tassels, the hood lacing, the lamellar lacing, the ties and knots, fray and torn strips, and stitching.

The plan is in `docs/tech/ronin-shinobi-build-plan.md`, Phase 4. Every part goes through the
detail passes in section 1 and must pass the checks in section 2.

## May touch

- `art/characters/ronin_shinobi/`
- `docs/tasks/todo/T-052-ronin-threading.md`, `docs/tasks/README.md`

## Done when

- [ ] Every part in this phase has reached the passes the plan gives it, with comparison images
      in `art/characters/ronin_shinobi/review/` and the human's sign-off.

## Notes
- 2026-11-29: The human closed the remaining Ronin phases. T-053 delivered hanging rags. Separate verification of the full threading checklist was not recorded.
