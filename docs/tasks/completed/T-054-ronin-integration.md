# T-054: Ronin Shinobi phase 6: motion, integration and replacing the Shinobi

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-054-ronin-integration`
- **Depends on:** T-053

## Goal

Tune all secondary motion together, set up close-up cloth simulation (T-037), build the levels of detail, swap the Ronin into the game in place of shinobi_mage.glb, re-check every clip, and retire the old Shinobi source.

The plan is in `docs/tech/ronin-shinobi-build-plan.md`, Phase 6. Every part goes through the
detail passes in section 1 and must pass the checks in section 2.

## May touch

- `art/characters/ronin_shinobi/`
- `docs/tasks/todo/T-054-ronin-integration.md`, `docs/tasks/README.md`

## Done when

- [ ] Every part in this phase has reached the passes the plan gives it, with comparison images
      in `art/characters/ronin_shinobi/review/` and the human's sign-off.

## Notes
- 2026-11-29: The human closed the remaining Ronin phases. T-056 already landed the in-game model swap. Separate LOD and legacy-source retirement verification was not recorded. The GPU cloth follow-up T-037 was canceled.
